"""Scrape daily/periodic Bangladesh Bank macro indicators into Supabase.

Targets `public.dashboard_metrics` and `public.dashboard_metric_history`
defined in `supabase/schema.sql`.

Indicators tracked:
- Policy Rate (Repo)           -> `policy_rate_repo`
- Call Money Rate (Weighted)   -> `call_money_rate`
- 91-Day T-Bill Yield          -> `tbill_91d_yield`
- USD/BDT Interbank Rate       -> `usd_bdt_interbank`
- Forex Reserve (BPM6)         -> `forex_reserve_bpm6`

Usage:
    python scrape_dashboard.py
    python scrape_dashboard.py --dry-run
"""

from __future__ import annotations

import argparse
import logging
import re
from dataclasses import dataclass
from datetime import date, datetime, timezone

import httpx
from bs4 import BeautifulSoup
from supabase import Client

from config import BB_BASE_URL, get_http_client, get_supabase_client

logger = logging.getLogger("scrape_dashboard")

# Public Bangladesh Bank key-indicator pages.
BB_EXCHANGE_RATE_URL = f"{BB_BASE_URL}/en/index.php/econdata/exchangerate"
BB_CALL_MONEY_URL = f"{BB_BASE_URL}/en/index.php/econdata/callmoney"
BB_RESERVES_URL = f"{BB_BASE_URL}/en/index.php/econdata/intreserve"
BB_TBILL_URL = f"{BB_BASE_URL}/en/index.php/econdata/tbill"
BB_KEY_INDICATORS_URL = f"{BB_BASE_URL}/en/index.php/econdata/index"


@dataclass(slots=True)
class MetricUpdate:
    metric_key: str
    category: str
    title: str
    display_value: str
    numeric_value: float
    delta_display: str
    delta_direction: str  # 'up' | 'down' | 'neutral'
    description: str
    last_updated_label: str
    display_order: int
    recorded_date: date


def _extract_first_float(text: str, pattern: str) -> float | None:
    match = re.search(pattern, text, re.IGNORECASE | re.DOTALL)
    if not match:
        return None
    raw = match.group(1).replace(",", "").strip()
    try:
        return float(raw)
    except ValueError:
        return None


def scrape_usd_bdt(client: httpx.Client) -> MetricUpdate | None:
    """Parse USD/BDT weighted interbank spot exchange rate."""
    try:
        resp = client.get(BB_EXCHANGE_RATE_URL)
        resp.raise_for_status()
        text = BeautifulSoup(resp.text, "lxml").get_text(" ", strip=True)
        rate = _extract_first_float(text, r"USD\s*(?:BDT)?\s*[:\-]?\s*([0-9]{2,3}\.[0-9]{1,4})")
        if rate is None:
            return None
        return MetricUpdate(
            metric_key="usd_bdt_interbank",
            category="forex_external",
            title="USD/BDT Interbank",
            display_value=f"৳{rate:.2f}",
            numeric_value=rate,
            delta_display="0.00%",
            delta_direction="neutral",
            description=(
                "Tracks the weighted interbank spot exchange rate under Bangladesh Bank’s "
                "crawling peg corridor, anchoring LC settlement quotes."
            ),
            last_updated_label="Today",
            display_order=4,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("USD/BDT scrape skipped: %s", exc)
        return None


def scrape_call_money(client: httpx.Client) -> MetricUpdate | None:
    """Parse weighted average overnight Call Money rate."""
    try:
        resp = client.get(BB_CALL_MONEY_URL)
        resp.raise_for_status()
        text = BeautifulSoup(resp.text, "lxml").get_text(" ", strip=True)
        rate = _extract_first_float(
            text, r"weighted\s*average[^\d]{0,30}([0-9]{1,2}\.[0-9]{1,2})"
        )
        if rate is None:
            return None
        return MetricUpdate(
            metric_key="call_money_rate",
            category="monetary_rates",
            title="Call Money Rate (Weighted Avg)",
            display_value=f"{rate:.2f}%",
            numeric_value=rate,
            delta_display="0.00%",
            delta_direction="neutral",
            description=(
                "Measures the weighted cost of overnight uncollateralized funds traded "
                "among banks, signaling immediate taka liquidity stress."
            ),
            last_updated_label="Today",
            display_order=2,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("Call money scrape skipped: %s", exc)
        return None


def scrape_forex_reserve_bpm6(client: httpx.Client) -> MetricUpdate | None:
    """Parse gross/BPM6 foreign exchange reserves in USD billions."""
    try:
        resp = client.get(BB_RESERVES_URL)
        resp.raise_for_status()
        text = BeautifulSoup(resp.text, "lxml").get_text(" ", strip=True)
        millions = _extract_first_float(
            text, r"BPM6[^\d]{0,40}([0-9]{2},?[0-9]{3}(?:\.[0-9]+)?)"
        )
        if millions is None:
            return None
        billions = millions / 1000.0 if millions > 1000 else millions
        return MetricUpdate(
            metric_key="forex_reserve_bpm6",
            category="forex_external",
            title="Forex Reserve (BPM6)",
            display_value=f"${billions:.2f}B",
            numeric_value=round(billions, 4),
            delta_display="+$0.00B",
            delta_direction="neutral",
            description=(
                "Represents IMF BPM6-aligned net usable reserves excluding encumbered funds, "
                "supporting import cover and correspondent banking confidence."
            ),
            last_updated_label="Today",
            display_order=5,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("Forex reserve scrape skipped: %s", exc)
        return None


def scrape_tbill_91d(client: httpx.Client) -> MetricUpdate | None:
    """Parse latest 91-Day Treasury Bill auction cut-off yield."""
    try:
        resp = client.get(BB_TBILL_URL)
        resp.raise_for_status()
        text = BeautifulSoup(resp.text, "lxml").get_text(" ", strip=True)
        yld = _extract_first_float(
            text, r"91[\s\-]*day[^\d]{0,35}([0-9]{1,2}\.[0-9]{1,2})"
        )
        if yld is None:
            return None
        return MetricUpdate(
            metric_key="tbill_91d_yield",
            category="monetary_rates",
            title="91-Day T-Bill Yield",
            display_value=f"{yld:.2f}%",
            numeric_value=yld,
            delta_display="0.00%",
            delta_direction="neutral",
            description=(
                "Serves as the primary short-term sovereign risk-free benchmark and shapes "
                "corporate lending pricing and SLR portfolio carry."
            ),
            last_updated_label="Today",
            display_order=3,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("91D T-Bill scrape skipped: %s", exc)
        return None


def scrape_policy_rate(client: httpx.Client) -> MetricUpdate | None:
    """Parse Policy Rate (Repo) from Bangladesh Bank key indicators summary."""
    try:
        resp = client.get(BB_KEY_INDICATORS_URL)
        resp.raise_for_status()
        text = BeautifulSoup(resp.text, "lxml").get_text(" ", strip=True)
        rate = _extract_first_float(
            text, r"(?:Policy|Repo)\s*Rate[^\d]{0,30}([0-9]{1,2}\.[0-9]{1,2})"
        )
        if rate is None:
            return None
        return MetricUpdate(
            metric_key="policy_rate_repo",
            category="monetary_rates",
            title="Policy Rate (Repo)",
            display_value=f"{rate:.2f}%",
            numeric_value=rate,
            delta_display="0.00%",
            delta_direction="neutral",
            description=(
                "Sets overnight central bank borrowing costs, shaping market liquidity "
                "and deposit repricing across commercial banks."
            ),
            last_updated_label="Today",
            display_order=1,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("Policy rate scrape skipped: %s", exc)
        return None


def compute_delta(
    supabase: Client,
    metric_key: str,
    new_value: float,
) -> tuple[str, str]:
    """Compare [new_value] against the previous stored numeric value."""
    existing = (
        supabase.table("dashboard_metrics")
        .select("numeric_value")
        .eq("metric_key", metric_key)
        .maybe_single()
        .execute()
    )
    if not existing or not existing.data or existing.data.get("numeric_value") is None:
        return ("0.00%", "neutral")

    prev = float(existing.data["numeric_value"])
    diff = new_value - prev
    if abs(diff) < 1e-4:
        return ("0.00%", "neutral")

    direction = "up" if diff > 0 else "down"
    sign = "+" if diff > 0 else ""
    if metric_key == "forex_reserve_bpm6":
        return (f"{sign}${diff:.2f}B", direction)
    if metric_key == "usd_bdt_interbank":
        pct = (diff / prev) * 100 if prev else 0.0
        return (f"{sign}{pct:.2f}%", direction)
    return (f"{sign}{diff:.2f}%", direction)


def upsert_metric(supabase: Client, metric: MetricUpdate) -> None:
    """Upsert current metric row and append point to `dashboard_metric_history`."""
    delta_display, delta_direction = compute_delta(
        supabase, metric.metric_key, metric.numeric_value
    )
    row = (
        supabase.table("dashboard_metrics")
        .upsert(
            {
                "metric_key": metric.metric_key,
                "category": metric.category,
                "title": metric.title,
                "display_value": metric.display_value,
                "numeric_value": metric.numeric_value,
                "delta_display": delta_display,
                "delta_direction": delta_direction,
                "description": metric.description,
                "last_updated_label": metric.last_updated_label,
                "display_order": metric.display_order,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
            on_conflict="metric_key",
        )
        .execute()
    )
    metric_id = row.data[0]["id"]
    supabase.table("dashboard_metric_history").upsert(
        {
            "metric_id": metric_id,
            "recorded_date": metric.recorded_date.isoformat(),
            "value": metric.numeric_value,
        },
        on_conflict="metric_id,recorded_date",
    ).execute()
    logger.info(
        "Updated %s = %s (%s)",
        metric.metric_key,
        metric.display_value,
        delta_display,
    )


def sync_dashboard(*, dry_run: bool = False) -> int:
    supabase = None if dry_run else get_supabase_client()
    scrapers = (
        scrape_policy_rate,
        scrape_call_money,
        scrape_tbill_91d,
        scrape_usd_bdt,
        scrape_forex_reserve_bpm6,
    )

    updated = 0
    with get_http_client() as http_client:
        for fn in scrapers:
            metric = fn(http_client)
            if metric is None:
                continue
            if dry_run:
                logger.info(
                    "[DRY-RUN] %s -> %s (%s)",
                    metric.metric_key,
                    metric.display_value,
                    metric.recorded_date,
                )
                updated += 1
                continue
            assert supabase is not None
            try:
                upsert_metric(supabase, metric)
                updated += 1
            except Exception as exc:
                logger.error("Failed upserting %s: %s", metric.metric_key, exc)

    logger.info("Dashboard sync finished. Metrics updated: %d", updated)
    return updated


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Sync Bangladesh Bank macro indicators into Supabase."
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Parse and log metrics without writing to Supabase.",
    )
    args = parser.parse_args()
    sync_dashboard(dry_run=args.dry_run)


if __name__ == "__main__":
    main()
