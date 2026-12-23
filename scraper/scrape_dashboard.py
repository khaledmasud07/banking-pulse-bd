"""Scrape daily/periodic Bangladesh Bank macro indicators into Supabase.

Targets `public.dashboard_metrics` and `public.dashboard_metric_history`
defined in `supabase/schema.sql`.

Indicators tracked:
- Policy Rate (Repo)           -> `policy_rate_repo`   (BB homepage / key indicators)
- Call Money Rate (Weighted)   -> `call_money_rate`    (/econdata/intrate)
- 91-Day T-Bill Yield / BCR    -> `tbill_91d_yield`    (/monetarypolicy/bcr91)
- USD/BDT Interbank Rate       -> `usd_bdt_interbank`  (/econdata/exchangerate)
- Forex Reserve (BPM6)         -> `forex_reserve_bpm6` (/econdata/intreserve)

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

# Verified official Bangladesh Bank key-indicator pages.
BB_HOME_URL = f"{BB_BASE_URL}/en/index.php"
BB_EXCHANGE_RATE_URL = f"{BB_BASE_URL}/en/index.php/econdata/exchangerate"
BB_INT_RATE_URL = f"{BB_BASE_URL}/en/index.php/econdata/intrate"
BB_CALL_MONEY_FALLBACK_URL = f"{BB_BASE_URL}/en/index.php/econdata/callmoney"
BB_RESERVES_URL = f"{BB_BASE_URL}/en/index.php/econdata/intreserve"
BB_TREASURY_URL = f"{BB_BASE_URL}/en/index.php/monetaryactivity/treasury"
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


def _extract_first_float(
    text: str,
    pattern: str,
    *,
    min_val: float | None = None,
    max_val: float | None = None,
) -> float | None:
    for match in re.finditer(pattern, text, re.IGNORECASE | re.DOTALL):
        raw = match.group(1).replace(",", "").strip()
        try:
            val = float(raw)
        except ValueError:
            continue
        if min_val is not None and val < min_val:
            continue
        if max_val is not None and val > max_val:
            continue
        return val
    return None


def _log_unmatched(label: str, url: str, text: str) -> None:
    snippet = " ".join(text.split())[:220]
    logger.warning(
        "%s pattern did not match on %s (len=%d). Preview: %s",
        label,
        url,
        len(text),
        snippet,
    )


def _fetch_soup_and_text(
    client: httpx.Client, url: str
) -> tuple[BeautifulSoup, str]:
    resp = client.get(url)
    resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "lxml")
    for tag in soup(["script", "style", "noscript"]):
        tag.decompose()
    text = " ".join(soup.get_text(" ", strip=True).split())
    return soup, text


def scrape_usd_bdt(client: httpx.Client) -> MetricUpdate | None:
    """Parse USD/BDT weighted average interbank rate (fallback to bid/spot)."""
    try:
        _, text = _fetch_soup_and_text(client, BB_EXCHANGE_RATE_URL)
        # Prefer Weighted Average Rate (WAR), otherwise USD bid/ask first rate.
        rate = (
            _extract_first_float(
                text,
                r"Weighted\s+Average[^\d]{0,30}([0-9]{2,3}\.[0-9]{1,4})",
                min_val=80,
                max_val=200,
            )
            or _extract_first_float(
                text,
                r"\bWAR\b[^\d]{0,20}([0-9]{2,3}\.[0-9]{1,4})",
                min_val=80,
                max_val=200,
            )
            or _extract_first_float(
                text,
                r"USD\s*(?:BDT)?\s*[:\-]?\s*([0-9]{2,3}\.[0-9]{1,4})",
                min_val=80,
                max_val=200,
            )
        )
        if rate is None:
            _log_unmatched("USD/BDT", BB_EXCHANGE_RATE_URL, text)
            return None
        return MetricUpdate(
            metric_key="usd_bdt_interbank",
            category="forex_external",
            title="USD/BDT Interbank",
            display_value=f"৳{rate:.2f}",
            numeric_value=round(rate, 4),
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
    """Parse latest weighted average Call Money Rate from /econdata/intrate."""
    for url in (BB_INT_RATE_URL, BB_CALL_MONEY_FALLBACK_URL):
        try:
            soup, text = _fetch_soup_and_text(client, url)

            rate: float | None = None
            month_label = "Today"

            # Strategy 1: Inspect table headers to locate Call Money column.
            for table in soup.select("table"):
                rows = table.find_all("tr")
                call_col_idx: int | None = None
                for row in rows:
                    cells = [
                        " ".join(c.get_text(" ", strip=True).split())
                        for c in row.find_all(["th", "td"])
                    ]
                    if not cells:
                        continue
                    joined = " ".join(cells).lower()
                    if call_col_idx is None and "call" in joined and "money" in joined:
                        for i, c in enumerate(cells):
                            if "call" in c.lower():
                                call_col_idx = i
                                break
                        continue
                    if call_col_idx is not None and len(cells) > call_col_idx:
                        cand = _extract_first_float(
                            cells[call_col_idx],
                            r"([0-9]{1,2}\.[0-9]{1,2})",
                            min_val=1.0,
                            max_val=25.0,
                        )
                        if cand is not None:
                            # Table rows are ordered oldest -> newest (Jan -> Nov);
                            # keep updating so we capture the most recent month.
                            rate = cand
                            if re.search(
                                r"(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)",
                                cells[0],
                                re.IGNORECASE,
                            ):
                                month_label = cells[0][:14]
                if rate is not None:
                    break

            # Strategy 2: Fallback text regex.
            if rate is None:
                rate = _extract_first_float(
                    text,
                    r"Call\s*Money(?:\s*Rate)?[^\d]{0,45}([0-9]{1,2}\.[0-9]{1,2})",
                    min_val=1.0,
                    max_val=25.0,
                )

            if rate is not None:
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
                    last_updated_label=month_label,
                    display_order=2,
                    recorded_date=date.today(),
                )
            _log_unmatched("Call Money", url, text)
        except Exception as exc:
            logger.warning("Call money fetch skipped (%s): %s", url, exc)
    return None


def scrape_forex_reserve_bpm6(client: httpx.Client) -> MetricUpdate | None:
    """Parse latest BPM6 international reserves (million US$ -> $XX.XXB)."""
    try:
        soup, text = _fetch_soup_and_text(client, BB_RESERVES_URL)

        billions: float | None = None
        period_label = "Today"

        # Strategy 1: Table parsing using BPM6 column header.
        for table in soup.select("table"):
            bpm6_idx: int | None = None
            for row in table.find_all("tr"):
                cells = [
                    " ".join(c.get_text(" ", strip=True).split())
                    for c in row.find_all(["th", "td"])
                ]
                if not cells:
                    continue
                if bpm6_idx is None:
                    for i, c in enumerate(cells):
                        if "bpm6" in c.lower():
                            bpm6_idx = i
                            break
                    continue
                if len(cells) > bpm6_idx:
                    val = _extract_first_float(
                        cells[bpm6_idx],
                        r"([0-9]{1,3},?[0-9]{3}(?:\.[0-9]+)?|[0-9]{2}\.[0-9]+)",
                        min_val=10.0,
                        max_val=100000.0,
                    )
                    if val is not None:
                        billions = val / 1000.0 if val > 500 else val
                        if cells[0] and len(cells[0]) <= 20:
                            period_label = cells[0]
                        break
            if billions is not None:
                break

        # Strategy 2: Row heuristic (two large numbers: Gross then BPM6 in US$ million).
        if billions is None:
            for row in soup.select("table tr"):
                row_text = " ".join(row.get_text(" ", strip=True).split())
                nums = re.findall(r"([0-9]{2},[0-9]{3}(?:\.[0-9]+)?)", row_text)
                if len(nums) >= 2:
                    bpm6_millions = float(nums[1].replace(",", ""))
                    billions = bpm6_millions / 1000.0
                    date_hit = re.search(
                        r"((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+20\d{2})",
                        row_text,
                        re.IGNORECASE,
                    )
                    if date_hit:
                        period_label = date_hit.group(1)
                    break

        # Strategy 3: Flat text fallback near "BPM6".
        if billions is None:
            raw_m = _extract_first_float(
                text,
                r"BPM6[^\d]{0,50}([0-9]{2},?[0-9]{3}(?:\.[0-9]+)?)",
                min_val=5000.0,
                max_val=100000.0,
            )
            if raw_m is not None:
                billions = raw_m / 1000.0

        if billions is None:
            _log_unmatched("Forex Reserve (BPM6)", BB_RESERVES_URL, text)
            return None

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
            last_updated_label=period_label,
            display_order=5,
            recorded_date=date.today(),
        )
    except Exception as exc:
        logger.warning("Forex reserve scrape skipped: %s", exc)
        return None


def scrape_tbill_91d(client: httpx.Client) -> MetricUpdate | None:
    """Parse 91-Day T-Bill cut-off yield from HTML key-indicator pages."""
    for url in (BB_HOME_URL, BB_TREASURY_URL, BB_KEY_INDICATORS_URL):
        try:
            soup, text = _fetch_soup_and_text(client, url)

            yld: float | None = None

            # Strategy 1: Table row mentioning 91-day / T-Bill.
            for row in soup.select("table tr"):
                row_text = " ".join(row.get_text(" ", strip=True).split())
                if re.search(r"(91\s*[\- ]?\s*days?|91d\s*t[\- ]?bill)", row_text, re.IGNORECASE):
                    cand = _extract_first_float(
                        row_text,
                        r"(?:cut[\s\-]*off|yield|rate|%)[^\d]{0,20}([0-9]{1,2}\.[0-9]{1,4})",
                        min_val=2.0,
                        max_val=25.0,
                    )
                    if cand is None:
                        cand = _extract_first_float(
                            row_text,
                            r"\b([0-9]{1,2}\.[0-9]{2,4})\b",
                            min_val=2.0,
                            max_val=25.0,
                        )
                    if cand is not None:
                        yld = cand
                        break

            # Strategy 2: Flat text regex.
            if yld is None:
                yld = _extract_first_float(
                    text,
                    r"91[\s\-]*(?:day|days)[^\d]{0,50}([0-9]{1,2}\.[0-9]{1,4})",
                    min_val=2.0,
                    max_val=25.0,
                )

            if yld is not None:
                return MetricUpdate(
                    metric_key="tbill_91d_yield",
                    category="monetary_rates",
                    title="91-Day T-Bill Yield",
                    display_value=f"{yld:.2f}%",
                    numeric_value=round(yld, 4),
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
            _log_unmatched("91D T-Bill", url, text)
        except Exception as exc:
            logger.warning("91D T-Bill fetch skipped (%s): %s", url, exc)
    return None


def scrape_policy_rate(client: httpx.Client) -> MetricUpdate | None:
    """Parse Policy Rate (Repo) from Bangladesh Bank homepage / key indicators."""
    for url in (BB_HOME_URL, BB_KEY_INDICATORS_URL):
        try:
            soup, text = _fetch_soup_and_text(client, url)

            rate: float | None = None
            for el in soup.find_all(["tr", "li", "div", "p"]):
                t = " ".join(el.get_text(" ", strip=True).split())
                if len(t) > 120:
                    continue
                if re.search(r"\b(policy\s*rate|repo\s*rate)\b", t, re.IGNORECASE):
                    cand = _extract_first_float(
                        t,
                        r"(?:policy|repo)\s*rate[^\d]{0,25}([0-9]{1,2}(?:\.[0-9]{1,2})?)\s*%?",
                        min_val=2.0,
                        max_val=25.0,
                    )
                    if cand is not None:
                        rate = cand
                        break

            if rate is None:
                rate = _extract_first_float(
                    text,
                    r"(?:policy|repo)\s*rate[^\d]{0,40}([0-9]{1,2}(?:\.[0-9]{1,2})?)\s*%",
                    min_val=2.0,
                    max_val=25.0,
                )

            if rate is not None:
                return MetricUpdate(
                    metric_key="policy_rate_repo",
                    category="monetary_rates",
                    title="Policy Rate (Repo)",
                    display_value=f"{rate:.2f}%",
                    numeric_value=round(rate, 4),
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
            _log_unmatched("Policy Rate (Repo)", url, text)
        except Exception as exc:
            logger.warning("Policy rate fetch skipped (%s): %s", url, exc)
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
