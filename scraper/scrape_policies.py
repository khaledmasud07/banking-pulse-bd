"""Smart Gemini AI-powered auto-updater for Bangladesh Bank Monetary Policy (MPS)
and Ministry of Finance Fiscal Policy (National Budget).

Zero-waste change detection:
1. Checks official BB MPS & MoF National Budget pages for the latest PDF URL.
2. Queries Supabase (`monetary_policy_statements`, `fiscal_policy_budgets`) first.
3. If the latest `pdf_url` is already stored in Supabase, skips PDF download and
   Gemini AI extraction completely (zero wasted tokens).
4. Only when a brand-new release PDF is detected:
   - Downloads the PDF to `/tmp/` (system temp dir)
   - Extracts strict JSON via Gemini (`gemini-2.5-flash`, `google-genai`)
   - Validates all numbers & Bangla/English dual-audience fields
   - Marks prior cycles `is_latest = false` and upserts the new row as `is_latest = true`.

Usage:
    python scrape_policies.py
    python scrape_policies.py --dry-run
    python scrape_policies.py --mps-only
    python scrape_policies.py --fiscal-only
"""

from __future__ import annotations

import argparse
import io
import json
import logging
import os
import re
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal
from urllib.parse import quote, urljoin, urlsplit, urlunsplit

import httpx
from bs4 import BeautifulSoup
from google import genai
from google.genai import types
from pydantic import BaseModel, Field
from supabase import Client, create_client

from config import (
    BB_BASE_URL,
    GEMINI_API_KEY,
    SUPABASE_URL,
    get_http_client,
)

logger = logging.getLogger("scrape_policies")

try:
    from pypdf import PdfReader
except ImportError:  # pragma: no cover - optional dependency
    PdfReader = None  # type: ignore[assignment]

POLICY_STORAGE_BUCKET = os.getenv("POLICY_STORAGE_BUCKET", "policy_pdfs").strip()
POLICY_GEMINI_MODEL = os.getenv("POLICY_GEMINI_MODEL", "gemini-2.5-flash").strip()
BB_MPS_WATCH_URLS: tuple[str, ...] = (
    f"{BB_BASE_URL}/en/index.php/monetaryactivity/monetarypolicy",
    f"{BB_BASE_URL}/en/index.php/monetarypolicy/mps",
)
MOF_HOME_URL = "https://mof.gov.bd/"
MOF_LEGACY_BUDGET_URL = "https://mof.gov.bd/site/view/budget_mof"
MOF_BUDGET_BRIEF_FALLBACK_URL = (
    "https://mof.gov.bd/pages/budget-mofs"
    "?filters=%7B%22budget_category%22%3A%2269402ff43a9d8304af772aad%22%7D"
)


# ---------------------------------------------------------------------------
# Strict Pydantic Schemas matching Supabase & Flutter PolicyModels
# ---------------------------------------------------------------------------


class MonetaryTargetMetricSchema(BaseModel):
    key: Literal[
        "cpi_inflation",
        "private_credit",
        "public_credit",
        "broad_money_m2",
        "domestic_credit",
        "gdp_growth",
    ]
    titleEn: str
    titleBn: str
    actual: float = Field(ge=-10.0, le=60.0)
    target: float = Field(ge=-10.0, le=60.0)
    maxScale: float = Field(ge=5.0, le=60.0)
    status: Literal["on_track", "above_target", "tightening"]
    citizenBn: str = Field(
        description="Plain-language Bangla impact for everyday citizens."
    )
    citizenEn: str = Field(
        description="Plain-language English impact for everyday citizens."
    )
    expertBn: str = Field(
        description="Technical Bangla analysis for bankers and economists."
    )
    expertEn: str = Field(
        description="Technical English analysis for bankers and economists."
    )
    technicalVariance: str = Field(
        description="Short variance summary, e.g. '+0.72 pp vs FY27 MPS ceiling'."
    )


class MonetaryDirectiveSchema(BaseModel):
    categoryKey: Literal["fx", "liquidity", "governance", "cmsme"]
    titleEn: str
    titleBn: str
    summaryBn: str
    summaryEn: str
    bulletsBn: list[str] = Field(min_length=2, max_length=5)
    bulletsEn: list[str] = Field(min_length=2, max_length=5)


class MpsExtractionPayload(BaseModel):
    period_code: str = Field(description="e.g. 'H1 FY27' or 'H2 FY27'")
    period_months: str = Field(description="e.g. 'Jul–Dec 2026' or 'Jan–Jun 2027'")
    fiscal_year: str = Field(description="e.g. 'FY 2026-27'")
    announcement_date: str = Field(description="e.g. '29 Jan 2027'")
    stance: str = Field(
        description="e.g. 'Tightening / Inflation Control' or 'Cautious Easing'"
    )
    repo_rate: float = Field(ge=0.0, le=25.0)
    sdf_rate: float = Field(ge=0.0, le=25.0)
    slf_rate: float = Field(ge=0.0, le=25.0)
    crr_rate: float = Field(ge=0.0, le=20.0)
    slr_rate: float = Field(ge=0.0, le=30.0)
    bank_rate: float = Field(ge=0.0, le=20.0)
    call_money_rate: float = Field(ge=0.0, le=25.0)
    targets: list[MonetaryTargetMetricSchema] = Field(min_length=4, max_length=8)
    directives: list[MonetaryDirectiveSchema] = Field(min_length=3, max_length=6)
    citizen_impact_bn: str = Field(
        description="2-3 sentence Bangla summary for everyday citizens."
    )
    economist_note_en: str = Field(
        description="2-3 sentence technical takeaway for bankers & economists."
    )


class FiscalHighlightSchema(BaseModel):
    key: Literal[
        "income_tax",
        "excise_duty",
        "source_tax",
        "corporate_tax",
        "adp_subsidy",
    ]
    titleEn: str
    titleBn: str
    headlineValue: str = Field(description="Short hero metric value, e.g. '৳3.50L Free'")
    badgeLabel: str = Field(description="1-2 word badge, e.g. 'Citizen Tax'")
    citizenBn: str
    citizenEn: str
    expertBn: str
    expertEn: str
    slabs: list[str] = Field(min_length=2, max_length=6)


class FiscalExtractionPayload(BaseModel):
    fiscal_year: str = Field(description="e.g. 'FY 2026–27' or 'FY 2027–28'")
    period_months: str = Field(description="e.g. 'Jul 2026 – Jun 2027'")
    budget_size_crore: float = Field(gt=50000.0, le=5000000.0)
    revenue_target_crore: float = Field(gt=20000.0, le=4000000.0)
    nbr_revenue_crore: float = Field(gt=10000.0, le=3500000.0)
    non_tax_revenue_crore: float = Field(ge=0.0, le=1000000.0)
    deficit_crore: float = Field(ge=0.0, le=2000000.0)
    deficit_pct_gdp: float = Field(ge=0.0, le=20.0)
    bank_borrowing_crore: float = Field(ge=0.0, le=1000000.0)
    non_bank_borrowing_crore: float = Field(ge=0.0, le=1000000.0)
    foreign_borrowing_crore: float = Field(ge=0.0, le=1000000.0)
    tax_highlights: list[FiscalHighlightSchema] = Field(min_length=4, max_length=6)
    citizen_impact_bn: str = Field(
        description="2-3 sentence Bangla summary for everyday citizens."
    )
    economist_note_en: str = Field(
        description="2-3 sentence fiscal-monetary transmission note for bankers."
    )


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _get_service_key() -> str:
    return (
        os.getenv("SUPABASE_SERVICE_ROLE_KEY", "").strip()
        or os.getenv("SUPABASE_SERVICE_KEY", "").strip()
    )


def _get_supabase_or_none() -> Client | None:
    key = _get_service_key()
    if not SUPABASE_URL or not key:
        return None
    return create_client(SUPABASE_URL, key)


def _normalize_url(url: str) -> str:
    parsed = urlsplit(url.strip())
    encoded_path = quote(parsed.path, safe="/%:@-._~!$&'()*+,;=")
    return urlunsplit(
        (parsed.scheme.lower(), parsed.netloc.lower(), encoded_path, parsed.query, "")
    )


def _safe_slug(raw: str) -> str:
    cleaned = re.sub(r"[^a-z0-9]+", "_", raw.strip().lower()).strip("_")
    return cleaned or f"cycle_{datetime.now(timezone.utc).strftime('%Y_%m')}"


def _is_bot_challenge(html: str) -> bool:
    lowered = html.lower()
    return (
        "please enable javascript to view the page content" in lowered
        or "what code is in the image" in lowered
    )


def _ensure_policy_bucket(supabase: Client) -> None:
    """Create the public `policy_pdfs` bucket if it does not exist yet."""
    try:
        buckets = supabase.storage.list_buckets()
        if any(getattr(b, "id", None) == POLICY_STORAGE_BUCKET for b in buckets):
            return
        supabase.storage.create_bucket(
            POLICY_STORAGE_BUCKET,
            options={"public": True},
        )
    except Exception as exc:
        logger.debug("Bucket check/create skipped for %s: %s", POLICY_STORAGE_BUCKET, exc)


def _mirror_pdf_to_storage(
    supabase: Client,
    pdf_path: Path,
    object_names: tuple[str, ...],
) -> str | None:
    """Upload a downloaded PDF into public Supabase Storage and return its URL."""
    _ensure_policy_bucket(supabase)
    pdf_bytes = pdf_path.read_bytes()
    primary_url: str | None = None
    for obj_name in object_names:
        try:
            supabase.storage.from_(POLICY_STORAGE_BUCKET).upload(
                obj_name,
                pdf_bytes,
                file_options={
                    "content-type": "application/pdf",
                    "upsert": "true",
                },
            )
            pub = supabase.storage.from_(POLICY_STORAGE_BUCKET).get_public_url(obj_name)
            if primary_url is None and isinstance(pub, str) and pub.startswith("http"):
                primary_url = pub
        except Exception as exc:
            logger.warning(
                "Storage mirror upload failed for %s/%s: %s",
                POLICY_STORAGE_BUCKET,
                obj_name,
                exc,
            )
    return primary_url


def _extract_nested_pdf_url(html: str, base_url: str) -> str | None:
    """Parse `<iframe src>`, `<embed src>`, `<a href>`, or `loadPDFDynamically` for a direct PDF."""
    soup = BeautifulSoup(html, "lxml")
    for tag_name, attr in (("iframe", "src"), ("embed", "src"), ("object", "data"), ("a", "href")):
        for el in soup.find_all(tag_name):
            val = (el.get(attr) or "").strip()
            if ".pdf" in val.lower():
                return _normalize_url(urljoin(base_url, val))
            if tag_name == "a":
                onclick = el.get("onclick") or ""
                m = re.search(
                    r"""loadPDFDynamically\(\s*['"]([^'"]+\.pdf)['"]\s*\)""",
                    onclick,
                    flags=re.IGNORECASE,
                )
                if m:
                    return _normalize_url(urljoin(base_url, m.group(1)))
    m = re.search(r"""https?://[^\s"'<>]+\.pdf""", html, flags=re.IGNORECASE)
    return _normalize_url(m.group(0)) if m else None


def _download_headers_for(url: str) -> dict[str, str]:
    lower = url.lower()
    referer = (
        "https://mof.gov.bd/"
        if ("mof.gov.bd" in lower or "oraclecloud" in lower)
        else "https://www.bb.org.bd/"
    )
    return {
        "User-Agent": (
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 "
            "(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"
        ),
        "Accept": "application/pdf,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        "Accept-Language": "en-US,en;q=0.9,bn;q=0.8",
        "Referer": referer,
    }


def _download_pdf_to_tmp(
    http_client: httpx.Client,
    pdf_url: str,
    name: str,
    *,
    min_bytes: int = 100 * 1024,
) -> Path:
    tmp_path = Path(tempfile.gettempdir()) / name
    current_url = pdf_url
    for _ in range(3):
        resp = http_client.get(
            current_url,
            headers=_download_headers_for(current_url),
            timeout=60.0,
        )
        resp.raise_for_status()
        # Strictly verify actual binary %PDF- magic header and > 100 KB size
        if resp.content.lstrip()[:5] == b"%PDF-":
            if len(resp.content) <= min_bytes:
                raise ValueError(
                    f"PDF smaller than expected ({len(resp.content)} bytes <= {min_bytes}): {current_url}"
                )
            tmp_path.write_bytes(resp.content)
            logger.info(
                "Verified binary %%PDF- (%d KB) saved to %s",
                len(resp.content) // 1024,
                tmp_path,
            )
            return tmp_path

        content_type = resp.headers.get("content-type", "").lower()
        if "html" in content_type or b"<html" in resp.content[:1024].lower():
            nested = _extract_nested_pdf_url(resp.text, str(resp.url))
            if nested and _normalize_url(nested) != _normalize_url(current_url):
                logger.info("Unwrapped HTML PDF container %s -> %s", current_url, nested)
                current_url = nested
                continue
        raise ValueError(f"URL did not return binary %%PDF- magic bytes: {current_url}")
    raise ValueError(f"Exceeded HTML unwrap depth without finding binary %%PDF-: {pdf_url}")


def _verify_public_storage_pdf(http_client: httpx.Client, public_url: str) -> None:
    resp = http_client.get(public_url, timeout=20.0)
    if resp.status_code != 200 or resp.content.lstrip()[:5] != b"%PDF-":
        raise RuntimeError(
            f"Storage verification failed for {public_url}: HTTP {resp.status_code}"
        )
    logger.info(
        "Verified live Supabase Storage PDF: HTTP %d (%d KB, %s)",
        resp.status_code,
        len(resp.content) // 1024,
        resp.headers.get("content-type", "application/pdf"),
    )


def _mirror_unmirrored_mps_rows(
    *,
    http_client: httpx.Client,
    supabase: Client,
    existing_rows: list[dict],
) -> None:
    """Backfill Supabase Storage mirror for any MPS row still pointing to bb.org.bd."""
    for row in existing_rows:
        curr_pdf = (row.get("pdf_url") or "").strip()
        src_url = (row.get("source_url") or curr_pdf).strip()
        if POLICY_STORAGE_BUCKET in curr_pdf or not src_url.startswith("http"):
            continue
        cycle_slug = _safe_slug(row["cycle_key"])
        obj_names: tuple[str, ...] = (
            ("mps_latest.pdf", f"mps_{cycle_slug}.pdf")
            if row.get("is_latest")
            else (f"mps_{cycle_slug}.pdf",)
        )
        tmp_mirror: Path | None = None
        try:
            tmp_mirror = _download_pdf_to_tmp(
                http_client, src_url, f"bb_mps_{cycle_slug}.pdf"
            )
            mirrored = _mirror_pdf_to_storage(supabase, tmp_mirror, obj_names)
            if mirrored:
                _verify_public_storage_pdf(http_client, mirrored)
                supabase.table("monetary_policy_statements").update(
                    {
                        "pdf_url": mirrored,
                        "source_url": src_url,
                        "updated_at": datetime.now(timezone.utc).isoformat(),
                    }
                ).eq("cycle_key", row["cycle_key"]).execute()
                logger.info(
                    "Backfill-mirrored MPS '%s' -> %s", row["cycle_key"], mirrored
                )
        except Exception as exc:
            logger.warning(
                "Could not mirror existing MPS '%s' (%s): %s",
                row["cycle_key"],
                src_url,
                exc,
            )
        finally:
            if tmp_mirror and tmp_mirror.exists():
                tmp_mirror.unlink(missing_ok=True)


def _extract_pdf_text(pdf_path: Path, max_chars: int = 85000) -> str:
    if PdfReader is None:
        return ""
    try:
        reader = PdfReader(str(pdf_path))
        chunks: list[str] = []
        for page in reader.pages[:45]:
            chunks.append(page.extract_text() or "")
            if sum(len(c) for c in chunks) >= max_chars:
                break
        return "\n".join(chunks)[:max_chars].strip()
    except Exception as exc:
        logger.warning("pypdf extraction failed for %s: %s", pdf_path, exc)
        return ""


def _build_gemini_contents(
    prompt: str,
    pdf_path: Path,
    extracted_text: str,
) -> list[object]:
    pdf_bytes = pdf_path.read_bytes()
    # Gemini 2.5 Flash handles inline PDF bytes cleanly up to 20 MB, giving exact
    # fidelity on tables and Bangla Unicode/legacy glyphs.
    if len(pdf_bytes) <= 18 * 1024 * 1024:
        return [
            types.Part.from_bytes(data=pdf_bytes, mime_type="application/pdf"),
            prompt,
        ]
    return [
        f"{prompt}\n\n--- EXTRACTED PDF TEXT ---\n{extracted_text[:80000]}",
    ]


# ---------------------------------------------------------------------------
# Watchers (Zero-Waste URL Detection)
# ---------------------------------------------------------------------------


def _score_mps_candidate(abs_url: str, hint_text: str) -> tuple[int, int, int]:
    """Return comparable recency tuple `(fiscal_or_cal_year, subperiod, english_bonus)`."""
    text = f"{abs_url} {hint_text}".lower()
    year = 0
    # Match fy27 / fy2027 / fy_26 style
    fy_match = re.search(r"fy[\s_-]*(?:20)?(\d{2})\b", text)
    if fy_match:
        year = 2000 + int(fy_match.group(1))
    else:
        for ym in re.finditer(r"(20[0-3]\d)", text):
            year = max(year, int(ym.group(1)))

    subperiod = 0
    q_match = re.search(r"\bq([1-4])\b|q([1-4])fy", text)
    if q_match:
        q_num = int(q_match.group(1) or q_match.group(2))
        subperiod = 10 + q_num
    elif "h2" in text or "jan" in text:
        subperiod = 2
    elif "h1" in text or "jul" in text:
        subperiod = 1

    if "badge" in text or "new" in text:
        subperiod += 1

    english_bonus = 1
    filename = abs_url.rsplit("/", 1)[-1].lower()
    if filename.startswith("sum_") or "summary" in hint_text.lower():
        english_bonus -= 5
    if filename.endswith("b.pdf") or "bangla" in hint_text.lower():
        english_bonus -= 2

    return (year, subperiod, english_bonus)


def discover_latest_mps_pdf(http_client: httpx.Client) -> str | None:
    """Inspect Bangladesh Bank MPS pages and return the latest MPS PDF URL.

    BB embeds most MPS links via `onclick='loadPDFDynamically("<url>")'` as
    well as `<a href>`. Candidates are ranked by extracted fiscal year & quarter/half.
    """
    for watch_url in BB_MPS_WATCH_URLS:
        try:
            resp = http_client.get(watch_url, timeout=25.0)
            if resp.status_code != 200:
                continue
            if _is_bot_challenge(resp.text):
                logger.warning(
                    "BB MPS page returned anti-bot challenge at %s; skipping MPS check.",
                    watch_url,
                )
                continue

            candidates: dict[str, tuple[int, int, int]] = {}

            def _push_candidate(raw_url: str, hint_text: str = "") -> None:
                raw_url = raw_url.strip()
                if ".pdf" not in raw_url.lower():
                    return
                abs_url = _normalize_url(urljoin(watch_url, raw_url))
                lower_all = f"{abs_url} {hint_text}".lower()
                if not any(
                    k in lower_all
                    for k in ("mps", "monetaryactivity/mps", "monetary policy")
                ):
                    return
                score = _score_mps_candidate(abs_url, hint_text)
                if abs_url not in candidates or score > candidates[abs_url]:
                    candidates[abs_url] = score

            soup = BeautifulSoup(resp.text, "lxml")
            for tag_name, attr in (("iframe", "src"), ("embed", "src")):
                for el in soup.find_all(tag_name):
                    src = (el.get(attr) or "").strip()
                    if src:
                        _push_candidate(src, el.get("title") or "")
            for anchor in soup.find_all("a"):
                txt = " ".join(anchor.get_text(" ", strip=True).split())
                parent_txt = " ".join(
                    (anchor.parent.get_text(" ", strip=True) if anchor.parent else txt).split()
                )
                onclick = anchor.get("onclick") or ""
                for m in re.finditer(
                    r"""loadPDFDynamically\(\s*['"]([^'"]+\.pdf)['"]\s*\)""",
                    onclick,
                    flags=re.IGNORECASE,
                ):
                    _push_candidate(m.group(1), parent_txt)
                href = anchor.get("href") or ""
                if href:
                    _push_candidate(href, parent_txt)

            if not candidates:
                for m in re.finditer(
                    r"""['"]((?:https?://|/|(?:\.\./)+)[^'"]*monetaryactivity/mps/[^'"]+\.pdf)['"]""",
                    resp.text,
                    flags=re.IGNORECASE,
                ):
                    _push_candidate(m.group(1))

            if candidates:
                best_url = max(candidates.items(), key=lambda kv: kv[1])[0]
                logger.info("Discovered BB MPS PDF: %s", best_url)
                return best_url
        except Exception as exc:
            logger.warning("Failed watching BB MPS page %s: %s", watch_url, exc)
    return None


def discover_latest_fiscal_pdf(http_client: httpx.Client) -> str | None:
    """Inspect Ministry of Finance pages for the latest Budget in Brief PDF URL."""
    prioritized_pages: list[str] = []
    secondary_pages: list[str] = []

    try:
        home = http_client.get(MOF_HOME_URL, timeout=25.0)
        if home.status_code == 200:
            soup = BeautifulSoup(home.text, "lxml")
            for a in soup.find_all("a", href=True):
                href = a["href"].strip()
                text = " ".join(a.get_text(" ", strip=True).split())
                lower_all = f"{href} {text}".lower()
                abs_page = urljoin(MOF_HOME_URL, href)
                if "বাজেট বক্তৃতা" in text or "budget speech" in lower_all:
                    if abs_page not in prioritized_pages:
                        prioritized_pages.append(abs_page)
                elif "সংক্ষিপ্তসার" in text or "budget in brief" in lower_all or "budget-mof" in lower_all:
                    if abs_page not in secondary_pages:
                        secondary_pages.append(abs_page)
    except Exception as exc:
        logger.warning("Failed reading MoF homepage %s: %s", MOF_HOME_URL, exc)

    candidate_pages: list[str] = [*prioritized_pages]
    for fallback_url in (
        MOF_LEGACY_BUDGET_URL,
        MOF_BUDGET_BRIEF_FALLBACK_URL,
        *secondary_pages,
    ):
        if fallback_url not in candidate_pages:
            candidate_pages.append(fallback_url)

    for page_url in candidate_pages:
        try:
            resp = http_client.get(page_url, timeout=25.0)
            if resp.status_code != 200:
                continue
            soup = BeautifulSoup(resp.text, "lxml")
            for a in soup.find_all("a", href=True):
                href = a["href"].strip()
                if ".pdf" not in href.lower():
                    continue
                abs_url = _normalize_url(urljoin(page_url, href))
                text = " ".join(a.get_text(" ", strip=True).split()).lower()
                if any(skip in text for skip in ("corrigendum", "errata", "training")):
                    continue
                logger.info("Discovered MoF Budget PDF: %s", abs_url)
                return abs_url

            for match in re.finditer(
                r"https?://[^\s\"'<>]+\.pdf", resp.text, flags=re.IGNORECASE
            ):
                abs_url = _normalize_url(match.group(0))
                if "office-mof" in abs_url or "mof.gov.bd" in abs_url:
                    logger.info("Discovered MoF Budget PDF (markup): %s", abs_url)
                    return abs_url
        except Exception as exc:
            logger.warning("Failed watching MoF page %s: %s", page_url, exc)
    return None


# ---------------------------------------------------------------------------
# Gemini Structured Extractors
# ---------------------------------------------------------------------------


def extract_mps_with_gemini(
    ai_client: genai.Client,
    pdf_path: Path,
    extracted_text: str,
) -> MpsExtractionPayload:
    prompt = """
You are a senior central bank economist and Bangladeshi financial analyst.
Analyze the attached Bangladesh Bank Monetary Policy Statement (MPS) PDF and extract
a complete, strictly accurate structured JSON payload covering BOTH:
1. Plain-language Bangla (বাংলা) and English explanations for everyday citizens (loans, savings/FDR, inflation).
2. Technical targets and policy directives for commercial bankers and economists.

Rules:
- Populate all 6 `targets` keys if figures exist in the MPS (cpi_inflation, private_credit, public_credit, broad_money_m2, domestic_credit, gdp_growth).
- Populate all 4 `directives` categoryKeys: `fx`, `liquidity`, `governance`, `cmsme` with 2-4 crisp bullets in both `bulletsBn` and `bulletsEn`.
- Ensure all rates (repo_rate, sdf_rate, slf_rate, crr_rate, slr_rate, bank_rate, call_money_rate) are accurate numeric percentages.
""".strip()

    contents = _build_gemini_contents(prompt, pdf_path, extracted_text)
    response = ai_client.models.generate_content(
        model=POLICY_GEMINI_MODEL,
        contents=contents,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=MpsExtractionPayload,
            temperature=0.1,
            automatic_function_calling=types.AutomaticFunctionCallingConfig(
                disable=True
            ),
        ),
    )
    if not response.text:
        raise RuntimeError("Empty Gemini response while parsing MPS PDF.")
    return MpsExtractionPayload.model_validate(json.loads(response.text))


def extract_fiscal_with_gemini(
    ai_client: genai.Client,
    pdf_path: Path,
    extracted_text: str,
) -> FiscalExtractionPayload:
    prompt = """
You are a senior Bangladesh fiscal economist and tax policy advisor.
Analyze the attached Ministry of Finance National Budget (Budget in Brief) PDF and extract
a complete, strictly accurate structured JSON payload covering BOTH:
1. Plain-language Bangla (বাংলা) and English explanations for everyday citizens (tax-free limit, bank excise duty slabs, deposit/Sanchayapatra source tax, household prices).
2. Technical fiscal & banking figures in Crore BDT (budget_size_crore, revenue_target_crore, nbr_revenue_crore, non_tax_revenue_crore, deficit_crore, deficit_pct_gdp, bank_borrowing_crore, non_bank_borrowing_crore, foreign_borrowing_crore).

Rules:
- Populate all 5 `tax_highlights` keys: `income_tax`, `excise_duty`, `source_tax`, `corporate_tax`, `adp_subsidy`, each with exact numeric slabs in `slabs` plus `citizenBn`, `citizenEn`, `expertBn`, `expertEn`.
""".strip()

    contents = _build_gemini_contents(prompt, pdf_path, extracted_text)
    response = ai_client.models.generate_content(
        model=POLICY_GEMINI_MODEL,
        contents=contents,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=FiscalExtractionPayload,
            temperature=0.1,
            automatic_function_calling=types.AutomaticFunctionCallingConfig(
                disable=True
            ),
        ),
    )
    if not response.text:
        raise RuntimeError("Empty Gemini response while parsing Fiscal Budget PDF.")
    return FiscalExtractionPayload.model_validate(json.loads(response.text))


# ---------------------------------------------------------------------------
# Sync Runners
# ---------------------------------------------------------------------------


def sync_monetary_policy(
    *,
    http_client: httpx.Client,
    supabase: Client | None,
    dry_run: bool,
) -> bool:
    source_pdf_url = discover_latest_mps_pdf(http_client)
    if not source_pdf_url:
        logger.info("No official BB MPS PDF URL detected on this run.")
        return False

    existing_rows: list[dict] = []
    if supabase is not None:
        existing_rows = (
            supabase.table("monetary_policy_statements")
            .select("cycle_key, pdf_url, source_url, display_order, is_latest")
            .execute()
            .data
            or []
        )
        if not dry_run:
            _mirror_unmirrored_mps_rows(
                http_client=http_client,
                supabase=supabase,
                existing_rows=existing_rows,
            )
        known_urls = {
            _normalize_url(url)
            for r in existing_rows
            for url in (r.get("pdf_url"), r.get("source_url"))
            if isinstance(url, str) and url.strip()
        }
        if _normalize_url(source_pdf_url) in known_urls:
            logger.info(
                "MPS pdf_url already synced in Supabase (%s) — skipping Gemini AI.",
                source_pdf_url,
            )
            return False

    if dry_run:
        logger.info(
            "[DRY-RUN] New MPS PDF detected: %s (would mirror to %s & extract via %s)",
            source_pdf_url,
            POLICY_STORAGE_BUCKET,
            POLICY_GEMINI_MODEL,
        )
        return True

    if not GEMINI_API_KEY:
        logger.warning("GEMINI_API_KEY unset; cannot extract new MPS %s.", source_pdf_url)
        return False

    ai_client = genai.Client(api_key=GEMINI_API_KEY)
    tmp_pdf: Path | None = None
    mirrored_url: str | None = None
    try:
        tmp_pdf = _download_pdf_to_tmp(http_client, source_pdf_url, "bb_mps_latest.pdf")
        extracted_text = _extract_pdf_text(tmp_pdf)
        payload = extract_mps_with_gemini(ai_client, tmp_pdf, extracted_text)
        cycle_key = _safe_slug(payload.period_code)
        if supabase is not None:
            mirrored_url = _mirror_pdf_to_storage(
                supabase,
                tmp_pdf,
                ("mps_latest.pdf", f"mps_{cycle_key}.pdf"),
            )
            if mirrored_url:
                _verify_public_storage_pdf(http_client, mirrored_url)
    finally:
        if tmp_pdf and tmp_pdf.exists():
            tmp_pdf.unlink(missing_ok=True)

    cycle_key = _safe_slug(payload.period_code)
    effective_pdf_url = mirrored_url or source_pdf_url
    if supabase is not None:
        # Mark older rows not latest & bump display_order by 1 so the new cycle leads.
        for row in existing_rows:
            if row["cycle_key"] != cycle_key:
                supabase.table("monetary_policy_statements").update(
                    {
                        "is_latest": False,
                        "display_order": int(row.get("display_order") or 1) + 1,
                    }
                ).eq("cycle_key", row["cycle_key"]).execute()

        record = {
            "cycle_key": cycle_key,
            "label": payload.period_code,
            "period_months": payload.period_months,
            "published_date": payload.announcement_date,
            "fiscal_year": payload.fiscal_year,
            "stance": payload.stance,
            "is_latest": True,
            "pdf_url": effective_pdf_url,
            "source_url": source_pdf_url,
            "repo_rate": round(payload.repo_rate, 2),
            "sdf_rate": round(payload.sdf_rate, 2),
            "slf_rate": round(payload.slf_rate, 2),
            "crr_rate": round(payload.crr_rate, 2),
            "slr_rate": round(payload.slr_rate, 2),
            "bank_rate": round(payload.bank_rate, 2),
            "call_money_rate": round(payload.call_money_rate, 2),
            "targets_json": [t.model_dump() for t in payload.targets],
            "directives_json": [d.model_dump() for d in payload.directives],
            "citizen_impact_bn": payload.citizen_impact_bn,
            "economist_note_en": payload.economist_note_en,
            "display_order": 1,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        supabase.table("monetary_policy_statements").upsert(
            record, on_conflict="cycle_key"
        ).execute()
        logger.info(
            "Upserted new MPS cycle '%s' (is_latest=true, pdf_url=%s).",
            cycle_key,
            effective_pdf_url,
        )
    return True


def sync_fiscal_policy(
    *,
    http_client: httpx.Client,
    supabase: Client | None,
    dry_run: bool,
) -> bool:
    pdf_url = discover_latest_fiscal_pdf(http_client)
    if not pdf_url:
        logger.info("No official MoF Budget PDF URL detected on this run.")
        return False

    existing_rows: list[dict] = []
    if supabase is not None:
        existing_rows = (
            supabase.table("fiscal_policy_budgets")
            .select("fy_key, pdf_url, display_order")
            .execute()
            .data
            or []
        )
        known_urls = {
            _normalize_url(r["pdf_url"])
            for r in existing_rows
            if isinstance(r.get("pdf_url"), str) and r["pdf_url"].strip()
        }
        if _normalize_url(pdf_url) in known_urls:
            logger.info(
                "Fiscal Budget pdf_url already exists in Supabase (%s) — skipping Gemini AI.",
                pdf_url,
            )
            return False

    if dry_run:
        logger.info(
            "[DRY-RUN] New Fiscal Budget PDF detected: %s (would extract via %s)",
            pdf_url,
            POLICY_GEMINI_MODEL,
        )
        return True

    if not GEMINI_API_KEY:
        logger.warning("GEMINI_API_KEY unset; cannot extract Budget %s.", pdf_url)
        return False

    ai_client = genai.Client(api_key=GEMINI_API_KEY)
    tmp_pdf: Path | None = None
    try:
        tmp_pdf = _download_pdf_to_tmp(http_client, pdf_url, "mof_budget_latest.pdf")
        extracted_text = _extract_pdf_text(tmp_pdf)
        payload = extract_fiscal_with_gemini(ai_client, tmp_pdf, extracted_text)
    finally:
        if tmp_pdf and tmp_pdf.exists():
            tmp_pdf.unlink(missing_ok=True)

    fy_key = _safe_slug(payload.fiscal_year)
    if supabase is not None:
        for row in existing_rows:
            if row["fy_key"] != fy_key:
                supabase.table("fiscal_policy_budgets").update(
                    {
                        "is_latest": False,
                        "display_order": int(row.get("display_order") or 1) + 1,
                    }
                ).eq("fy_key", row["fy_key"]).execute()

        record = {
            "fy_key": fy_key,
            "label": payload.fiscal_year,
            "period_months": payload.period_months,
            "is_latest": True,
            "pdf_url": pdf_url,
            "total_budget_crore": round(payload.total_budget_crore, 2),
            "revenue_target_crore": round(payload.revenue_target_crore, 2),
            "nbr_revenue_crore": round(payload.nbr_revenue_crore, 2),
            "non_tax_revenue_crore": round(payload.non_tax_revenue_crore, 2),
            "deficit_crore": round(payload.deficit_crore, 2),
            "deficit_gdp_pct": round(payload.deficit_pct_gdp, 2),
            "bank_borrowing_crore": round(payload.bank_borrowing_crore, 2),
            "non_bank_borrowing_crore": round(payload.non_bank_borrowing_crore, 2),
            "foreign_borrowing_crore": round(payload.foreign_borrowing_crore, 2),
            "highlights_json": [h.model_dump() for h in payload.tax_highlights],
            "citizen_impact_bn": payload.citizen_impact_bn,
            "economist_note_en": payload.economist_note_en,
            "display_order": 1,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        supabase.table("fiscal_policy_budgets").upsert(
            record, on_conflict="fy_key"
        ).execute()
        logger.info("Upserted new Fiscal Budget '%s' (is_latest=true).", fy_key)
    return True


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Smart zero-waste auto-updater for BB Monetary Policy & MoF Fiscal Policy."
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Check remote URLs & Supabase without downloading large PDFs or writing rows.",
    )
    parser.add_argument("--mps-only", action="store_true", help="Only watch BB MPS.")
    parser.add_argument("--fiscal-only", action="store_true", help="Only watch MoF Budget.")
    args = parser.parse_args()

    run_mps = not args.fiscal_only
    run_fiscal = not args.mps_only

    supabase = _get_supabase_or_none()
    if supabase is None and not args.dry_run:
        logger.warning(
            "SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY / SUPABASE_SERVICE_KEY missing; "
            "running in watch-only mode."
        )

    with get_http_client() as http_client:
        if run_mps:
            try:
                sync_monetary_policy(
                    http_client=http_client,
                    supabase=supabase,
                    dry_run=args.dry_run,
                )
            except Exception as exc:
                logger.warning("Monetary policy watcher failed cleanly: %s", exc)

        if run_fiscal:
            try:
                sync_fiscal_policy(
                    http_client=http_client,
                    supabase=supabase,
                    dry_run=args.dry_run,
                )
            except Exception as exc:
                logger.warning("Fiscal policy watcher failed cleanly: %s", exc)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
