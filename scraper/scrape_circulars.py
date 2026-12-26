"""Scrape Bangladesh Bank circulars (2010–2026 backfill + incremental), detect
superseded/amended references, and upsert direct BB PDF URLs into Supabase.

Zero Supabase Storage uploads: stores official `https://www.bb.org.bd/...` PDF
URLs directly in `public.circulars.pdf_url`.

Usage:
    python scrape_circulars.py
    python scrape_circulars.py --start-year 2010 --end-year 2026
    python scrape_circulars.py --start-year 2010 --dry-run
    python scrape_circulars.py --departments BRPD FEID DOS
"""

from __future__ import annotations

import argparse
import io
import json
import logging
import re
from dataclasses import dataclass, field
from datetime import date, datetime
from pathlib import Path
from typing import Iterable
from urllib.parse import quote, unquote, urljoin, urlparse, urlsplit, urlunsplit

import httpx
from bs4 import BeautifulSoup
from supabase import Client

from config import (
    BB_BASE_URL,
    GEMINI_API_KEY,
    GEMINI_MODEL,
    MAX_CIRCULARS_PER_DEPT,
    get_http_client,
    get_supabase_client,
)

logger = logging.getLogger("scrape_circulars")

try:
    from pypdf import PdfReader
except ImportError:  # pragma: no cover - optional dependency
    PdfReader = None  # type: ignore[assignment]

try:
    from google import genai
    from google.genai import types as genai_types
except ImportError:  # pragma: no cover - optional dependency
    genai = None  # type: ignore[assignment]
    genai_types = None  # type: ignore[assignment]

BB_CIRCULARS_URL = f"{BB_BASE_URL}/en/index.php/mediaroom/circular"

SUPPORTED_DEPARTMENTS: tuple[str, ...] = (
    "BRPD",
    "FEID",
    "DOS",
    "DFIM",
    "PSD",
    "SMESPD",
    "ACD",
)

DEPARTMENT_ALIASES: dict[str, str] = {
    "BRPD": "BRPD",
    "IBRPD": "BRPD",
    "SFD": "BRPD",
    "MPD": "BRPD",
    "FEID": "FEID",
    "FEPD": "FEID",
    "FEOD": "FEID",
    "FE": "FEID",
    "FRTMD": "FEID",
    "DOS": "DOS",
    "DBI": "DOS",
    "DMD": "DOS",
    "SD": "DOS",
    "BFIU": "DOS",
    "AML": "DOS",
    "DFIM": "DFIM",
    "FCRPD": "DFIM",
    "FID": "DFIM",
    "PSD": "PSD",
    "PSSD": "PSD",
    "SMESPD": "SMESPD",
    "SMEDP": "SMESPD",
    "SME": "SMESPD",
    "ACD": "ACD",
    "ACFID": "ACD",
}

INVALID_TITLES: set[str] = {
    "",
    "download",
    "pdf",
    "view",
    "english",
    "bangla",
    "bengali",
    "click here",
    "not available",
    "n/a",
    "-",
}

KEYWORD_TAGS: tuple[str, ...] = (
    "NPL",
    "Loan Classification",
    "Provisioning",
    "LC",
    "FX",
    "Remittance",
    "CRR",
    "SLR",
    "LCR",
    "Repo",
    "MFS",
    "BanglaQR",
    "CMSME",
    "NBFI",
    "Governance",
    "Liquidity",
    "Export",
    "Import",
    "Subsidy",
    "Agriculture",
)


@dataclass(slots=True)
class DetectedReference:
    target_circular_no: str
    relation_type: str  # 'supersedes' | 'amends' | 'clarifies'
    notes: str


@dataclass(slots=True)
class ScrapedCircular:
    circular_no: str
    department: str
    title: str
    issue_date: date
    source_pdf_url: str
    status: str = "active"
    deadline_date: date | None = None
    is_master: bool = False
    tags: list[str] = field(default_factory=list)
    references: list[DetectedReference] = field(default_factory=list)


def sanitize_pdf_url(raw_href: str) -> str:
    """Resolve relative BB href and percent-encode spaces/special characters cleanly."""
    cleaned = raw_href.strip().replace("\\", "/")
    joined = urljoin(f"{BB_BASE_URL}/", cleaned)
    parts = urlsplit(joined)
    safe_path = quote(unquote(parts.path), safe="/:@-._~!$&'()*+,;=")
    safe_query = quote(unquote(parts.query), safe="=&:@-._~!$'()*+,;/")
    return urlunsplit((parts.scheme, parts.netloc, safe_path, safe_query, ""))


def parse_bb_date(raw: str) -> date | None:
    """Parse common date strings published on bb.org.bd (including `23/12/26`)."""
    cleaned = " ".join(raw.replace(",", " ").replace(".", "/").split())
    if not cleaned:
        return None
    for fmt in (
        "%d/%m/%y",
        "%d/%m/%Y",
        "%d-%m-%y",
        "%d-%m-%Y",
        "%Y-%m-%d",
        "%b %d %Y",
        "%B %d %Y",
        "%d %b %Y",
        "%d %B %Y",
    ):
        try:
            parsed = datetime.strptime(cleaned, fmt).date()
            if 1970 <= parsed.year <= date.today().year + 1:
                return parsed
        except ValueError:
            continue
    hit = re.search(r"(\d{1,2}/\d{1,2}/\d{2,4})", cleaned)
    if hit:
        token = hit.group(1)
        for fmt in ("%d/%m/%y", "%d/%m/%Y"):
            try:
                parsed = datetime.strptime(token, fmt).date()
                if 1970 <= parsed.year <= date.today().year + 1:
                    return parsed
            except ValueError:
                continue
    return None


def infer_department(text: str, pdf_url: str) -> str:
    """Detect Bangladesh Bank department from row text or PDF filename."""
    combined = f"{text} {Path(urlparse(pdf_url).path).name}".upper()
    for prefix, mapped in sorted(
        DEPARTMENT_ALIASES.items(), key=lambda kv: len(kv[0]), reverse=True
    ):
        if re.search(rf"\b{re.escape(prefix)}(?:-\d+)?\b", combined):
            return mapped
    return "BRPD"


def infer_tags(title: str, department: str) -> list[str]:
    lower = title.lower()
    matched = [tag for tag in KEYWORD_TAGS if tag.lower() in lower]
    if "master" in lower and "Master Circular" not in matched:
        matched.insert(0, "Master Circular")
    if department not in matched:
        matched.insert(0, department)
    return matched[:6]


def infer_is_master(title: str, circular_no: str) -> bool:
    combined = f"{circular_no} {title}".lower()
    return any(
        kw in combined
        for kw in (
            "master circular",
            "master guideline",
            "gfet",
            "single borrower",
            "loan classification",
            "risk management guideline",
            "bfiu",
        )
    )


def infer_status(title: str) -> str:
    lower = title.lower()
    if "supersed" in lower:
        return "superseded"
    if "amend" in lower or "revis" in lower or "modif" in lower or "re-fix" in lower:
        return "amended"
    return "active"


def is_invalid_title(text: str) -> bool:
    cleaned = " ".join(text.split()).strip(" :–—-").lower()
    return cleaned in INVALID_TITLES or len(cleaned) < 6


def is_valid_circular_payload(title: str, pdf_url: str) -> bool:
    """Strict pre-upsert guard blocking junk titles or non-BB PDF URLs."""
    cleaned = " ".join(title.split()).strip(" :–—-")
    if cleaned.lower() in {"download", "pdf", "view", ""} or len(cleaned) < 6:
        return False
    if is_invalid_title(cleaned):
        return False
    if "bb.org.bd" not in pdf_url.lower():
        return False
    return True


def _ensure_year_suffix(circ_no: str, year: int) -> str:
    if re.search(r"\b(?:19|20)\d{2}\b", circ_no):
        return circ_no
    return f"{circ_no} ({year})"


def split_circular_no_and_title(
    description: str,
    department: str,
    issue_date: date,
    source_pdf_url: str,
) -> tuple[str, str]:
    """Split `BRPD-1 Circular Letter No. 43: Special policy support...` cleanly."""
    clean = " ".join(description.split()).strip()

    match = re.match(
        r"^([A-Za-z0-9\-&/ ]{2,24}Circular(?:\s+Letter)?\s+No\.?\s*[\dA-Za-z\-/]+)\s*[:\-–—]?\s*(.*)$",
        clean,
        re.IGNORECASE,
    )
    if match:
        circ_no = _ensure_year_suffix(" ".join(match.group(1).split()), issue_date.year)
        subject = " ".join(match.group(2).split()).strip(" :–—-")
        if not is_invalid_title(subject):
            return circ_no[:120], subject[:280]
        return circ_no[:120], ""

    embedded = re.search(
        r"([A-Za-z]{2,8}(?:-\d+)?\s+Circular(?:\s+Letter)?\s+No\.?\s*[\dA-Za-z\-/]+)",
        clean,
        re.IGNORECASE,
    )
    if embedded:
        circ_no = _ensure_year_suffix(
            " ".join(embedded.group(1).split()), issue_date.year
        )
        subject = clean.replace(embedded.group(1), "").strip(" :–—-")
        return circ_no[:120], ("" if is_invalid_title(subject) else subject[:280])

    stem = Path(unquote(urlparse(source_pdf_url).path)).stem
    readable_stem = re.sub(r"[_\-]+", " ", stem).strip()
    short_id = (
        readable_stem[-16:].upper()
        if readable_stem
        else issue_date.strftime("%d%m%y")
    )
    circ_no = _ensure_year_suffix(f"{department} Circular ({short_id})", issue_date.year)
    subject = "" if is_invalid_title(clean) else clean[:280]
    return circ_no[:120], subject


def extract_pdf_text(pdf_bytes: bytes, max_pages: int = 4) -> str:
    """Extract leading plain text from a circular PDF when pypdf is installed."""
    if PdfReader is None:
        return ""
    try:
        reader = PdfReader(io.BytesIO(pdf_bytes))
        pages = reader.pages[:max_pages]
        return "\n".join((p.extract_text() or "") for p in pages)
    except Exception:
        return ""


def extract_title_from_text(text: str) -> str:
    """Fallback subject extraction from extracted PDF text."""
    if not text:
        return ""
    subj = re.search(
        r"Subject\s*[:\-]\s*(.+?)(?:\n\s*\n|Dear\s+Sir|Please\s+refer|1\.|$)",
        text,
        re.IGNORECASE | re.DOTALL,
    )
    if subj:
        candidate = " ".join(subj.group(1).split())
        if not is_invalid_title(candidate):
            return candidate[:240]
    for line in text.splitlines():
        clean = " ".join(line.split())
        if (
            len(clean) >= 24
            and not is_invalid_title(clean)
            and "bangladesh bank" not in clean.lower()
        ):
            return clean[:240]
    return ""


def _normalize_circular_ref(raw: str) -> str:
    clean = " ".join(raw.split()).strip(" .,:;)")
    clean = re.sub(r"\bCircular\s+Letter\s+No\.?", "Circular Letter No.", clean, flags=re.I)
    clean = re.sub(r"\bCircular\s+No\.?", "Circular No.", clean, flags=re.I)
    return clean


def detect_circular_references(
    title: str,
    pdf_text: str = "",
    current_circular_no: str = "",
    *,
    allow_ai: bool = False,
) -> list[DetectedReference]:
    """Detect references to older circulars using regex (+ optional Gemini on PDF text)."""
    corpus = f"{title}\n{pdf_text[:6000]}".strip()
    if not corpus:
        return []

    patterns: list[tuple[str, str]] = [
        (
            r"(?:in\s+supersession\s+of|supersed(?:ing|es)|replaces?)\s+(?:our\s+|earlier\s+)?([A-Z]{2,8}(?:-\d+)?\s+Circular(?:\s+Letter)?\s+No\.?\s*[\w/\-]+(?:\s+dated\s+[\d./-]+|\s*\(\d{4}\))?)",
            "supersedes",
        ),
        (
            r"(?:partial\s+modification\s+of|amends?|amendment\s+to|modif(?:y|ies|ying))\s+(?:our\s+)?([A-Z]{2,8}(?:-\d+)?\s+Circular(?:\s+Letter)?\s+No\.?\s*[\w/\-]+(?:\s+dated\s+[\d./-]+|\s*\(\d{4}\))?)",
            "amends",
        ),
        (
            r"(?:please\s+refer\s+to|refer\s+to|attention\s+is\s+invited\s+to|in\s+continuation\s+of|read\s+with)\s+(?:our\s+)?([A-Z]{2,8}(?:-\d+)?\s+Circular(?:\s+Letter)?\s+No\.?\s*[\w/\-]+(?:\s+dated\s+[\d./-]+|\s*\(\d{4}\))?)",
            "clarifies",
        ),
    ]

    found: dict[str, DetectedReference] = {}
    current_norm = _normalize_circular_ref(current_circular_no).lower()

    for regex, rel_type in patterns:
        for match in re.finditer(regex, corpus, flags=re.IGNORECASE):
            ref_raw = _normalize_circular_ref(match.group(1))
            if not ref_raw or ref_raw.lower() == current_norm:
                continue
            key = f"{rel_type}:{ref_raw.lower()}"
            if key not in found:
                snippet = " ".join(match.group(0).split())[:160]
                found[key] = DetectedReference(
                    target_circular_no=ref_raw,
                    relation_type=rel_type,
                    notes=f"Auto-detected: {snippet}",
                )

    if (
        allow_ai
        and not found
        and GEMINI_API_KEY
        and genai is not None
        and genai_types is not None
        and len(pdf_text.strip()) > 120
    ):
        try:
            ai = genai.Client(api_key=GEMINI_API_KEY)
            prompt = (
                "Extract any referenced older Bangladesh Bank circular numbers from the text below. "
                "Return JSON array of objects with keys: target_circular_no, relation_type (one of supersedes, amends, clarifies), notes.\n\n"
                f"Current circular: {current_circular_no}\nText:\n{corpus[:3000]}"
            )
            resp = ai.models.generate_content(
                model=GEMINI_MODEL,
                contents=prompt,
                config=genai_types.GenerateContentConfig(
                    response_mime_type="application/json",
                    temperature=0.1,
                ),
            )
            if resp.text:
                parsed = json.loads(resp.text)
                if isinstance(parsed, list):
                    for entry in parsed[:5]:
                        t_no = _normalize_circular_ref(str(entry.get("target_circular_no", "")))
                        rel = str(entry.get("relation_type", "clarifies")).lower()
                        if rel not in ("supersedes", "amends", "clarifies") or not t_no:
                            continue
                        if t_no.lower() != current_norm:
                            found[f"{rel}:{t_no.lower()}"] = DetectedReference(
                                target_circular_no=t_no,
                                relation_type=rel,
                                notes=str(entry.get("notes", "Detected via Gemini")),
                            )
        except Exception as exc:
            logger.debug("Gemini reference fallback skipped: %s", exc)

    return list(found.values())


def parse_circular_listing(
    html: str,
    allowed_departments: set[str] | None = None,
    max_items: int | None = None,
) -> list[ScrapedCircular]:
    """Parse real columns from `bb.org.bd/en/index.php/mediaroom/circular`.

    Each row has `td[0]` date, `td[1]` title, `td[2]` English PDF, `td[3]` Bangla PDF.
    """
    soup = BeautifulSoup(html, "lxml")
    results: list[ScrapedCircular] = []
    seen_urls: set[str] = set()

    for row in soup.select("table tr"):
        tds = row.find_all("td")
        if len(tds) < 2:
            continue

        # Prefer English PDF in td[2], then Bangla PDF in td[3], avoiding td[1] Excel attachments
        pdf_links = []
        for td in tds[2:]:
            pdf_links.extend(td.select('a[href$=".pdf"], a[href*=".pdf?"]'))
        if not pdf_links:
            pdf_links = row.select('a[href$=".pdf"], a[href*=".pdf?"]')
        if not pdf_links:
            continue

        # Extract date and subject strictly from table columns (never from PDF link anchor text)
        date_text = " ".join(tds[0].get_text(" ", strip=True).split())
        issue_date = parse_bb_date(date_text)
        if issue_date is None:
            continue

        title_cell_text = ""
        if len(tds) >= 2:
            subject_td = BeautifulSoup(str(tds[1]), "html.parser")
            for a_tag in subject_td.select("a"):
                if " ".join(a_tag.get_text(" ", strip=True).split()).lower() in INVALID_TITLES:
                    a_tag.decompose()
            candidate_subject = " ".join(subject_td.get_text(" ", strip=True).split())
            if not is_invalid_title(candidate_subject):
                title_cell_text = candidate_subject

        if not title_cell_text:
            candidates = []
            for td in tds[1:]:
                td_copy = BeautifulSoup(str(td), "html.parser")
                for a_tag in td_copy.select('a[href$=".pdf"], a[href*=".pdf?"]'):
                    a_tag.decompose()
                text_val = " ".join(td_copy.get_text(" ", strip=True).split())
                if (
                    text_val
                    and not is_invalid_title(text_val)
                    and not re.fullmatch(r"\d{1,2}[/-]\d{1,2}[/-]\d{2,4}", text_val)
                ):
                    candidates.append(text_val)
            if candidates:
                title_cell_text = max(candidates, key=len)

        if not title_cell_text or is_invalid_title(title_cell_text):
            continue

        chosen_href = str(pdf_links[0]["href"])
        source_pdf_url = sanitize_pdf_url(chosen_href)
        if (
            not source_pdf_url
            or "bb.org.bd" not in source_pdf_url.lower()
            or source_pdf_url in seen_urls
        ):
            continue
        seen_urls.add(source_pdf_url)

        department = infer_department(title_cell_text, source_pdf_url)

        if allowed_departments and department not in allowed_departments:
            continue

        circular_no, title = split_circular_no_and_title(
            title_cell_text, department, issue_date, source_pdf_url
        )

        final_title = title or title_cell_text
        if not is_valid_circular_payload(final_title, source_pdf_url):
            continue
        results.append(
            ScrapedCircular(
                circular_no=circular_no,
                department=department,
                title=final_title[:280],
                issue_date=issue_date,
                source_pdf_url=source_pdf_url,
                status=infer_status(final_title),
                is_master=infer_is_master(final_title, circular_no),
                tags=infer_tags(final_title, department),
            )
        )

        if max_items is not None and max_items > 0 and len(results) >= max_items:
            break

    return results


def fetch_listing_for_window(
    http_client: httpx.Client,
    *,
    start_year: int,
    end_year: int,
    departments: set[str],
    max_items: int | None,
) -> list[ScrapedCircular]:
    """Fetch BB's complete circular archive and slice cleanly year-by-year."""
    collected: list[ScrapedCircular] = []
    seen_urls: set[str] = set()
    seen_nos: set[str] = set()

    # BB publishes all historical circulars (~4,872 rows, 2000-2026) directly on GET
    resp = http_client.get(BB_CIRCULARS_URL, timeout=45.0)
    resp.raise_for_status()
    all_parsed = parse_circular_listing(
        resp.text,
        allowed_departments=departments or None,
        max_items=None,
    )

    for year in range(end_year, start_year - 1, -1):
        year_items = [item for item in all_parsed if item.issue_date.year == year]
        logger.info("Year %d: %d matching PDF circulars found.", year, len(year_items))
        for item in year_items:
            no_key = item.circular_no.strip().lower()
            if item.source_pdf_url in seen_urls or no_key in seen_nos:
                continue
            seen_urls.add(item.source_pdf_url)
            seen_nos.add(no_key)
            collected.append(item)
            if max_items is not None and max_items > 0 and len(collected) >= max_items:
                return collected

    return collected


def fetch_existing_circular_map(client: Client) -> dict[str, dict]:
    """Return existing circulars keyed by lowercased `circular_no` (paginated)."""
    by_no: dict[str, dict] = {}
    offset = 0
    page_size = 1000
    while True:
        response = (
            client.table("circulars")
            .select("id, circular_no, status")
            .range(offset, offset + page_size - 1)
            .execute()
        )
        batch = response.data or []
        for row in batch:
            no = row.get("circular_no")
            if no:
                by_no[no.strip().lower()] = row
        if len(batch) < page_size:
            break
        offset += page_size
    return by_no


def _match_existing_circular(
    ref_no: str, existing_by_no: dict[str, dict]
) -> dict | None:
    """Fuzzy-match a referenced circular number like `BRPD Circular No. 05`."""
    norm = _normalize_circular_ref(ref_no).lower()
    if norm in existing_by_no:
        return existing_by_no[norm]

    core = re.sub(r"(\(\d{4}\)|dated\s+[\d./-]+)", "", norm).strip()
    for key, row in existing_by_no.items():
        if core and (core in key or key in core):
            return row
    return None


def download_pdf(http_client: httpx.Client, url: str) -> bytes:
    response = http_client.get(url, timeout=45.0)
    response.raise_for_status()
    data = response.content
    if not data.startswith(b"%PDF"):
        logger.warning("URL did not return a standard %%PDF header: %s", url)
    return data


def apply_detected_references(
    supabase: Client,
    child_row: dict,
    references: list[DetectedReference],
    existing_by_no: dict[str, dict],
) -> int:
    """Insert `circular_amendments` rows and mark older circular as superseded/amended."""
    links_created = 0
    for ref in references:
        parent_row = _match_existing_circular(ref.target_circular_no, existing_by_no)
        if not parent_row or not parent_row.get("id") or parent_row["id"] == child_row.get("id"):
            continue

        try:
            supabase.table("circular_amendments").upsert(
                {
                    "parent_circular_id": parent_row["id"],
                    "child_circular_id": child_row["id"],
                    "relation_type": ref.relation_type,
                    "notes": ref.notes[:240],
                },
                on_conflict="parent_circular_id,child_circular_id",
            ).execute()
            links_created += 1

            if ref.relation_type in ("supersedes", "amends"):
                new_status = (
                    "superseded" if ref.relation_type == "supersedes" else "amended"
                )
                if parent_row.get("status") != "superseded":
                    supabase.table("circulars").update(
                        {"status": new_status}
                    ).eq("id", parent_row["id"]).execute()
                    parent_row["status"] = new_status
        except Exception as exc:
            logger.debug("Skipping reference link (%s): %s", ref.target_circular_no, exc)

    return links_created


def cleanup_corrupted_circulars(supabase: Client) -> int:
    """Self-healing cleanup: remove junk-titled or non-bb.org.bd circular rows."""
    deleted = 0
    for bad_title in ("Download", "pdf", "view", ""):
        try:
            res_title = (
                supabase.table("circulars")
                .delete()
                .ilike("title", bad_title)
                .execute()
            )
            deleted += len(res_title.data or [])
        except Exception as exc:
            logger.warning("Cleanup failed deleting title='%s': %s", bad_title, exc)

    try:
        res_url = (
            supabase.table("circulars")
            .delete()
            .not_.ilike("pdf_url", "%bb.org.bd%")
            .execute()
        )
        deleted += len(res_url.data or [])
    except Exception as exc:
        logger.warning("Cleanup failed deleting non-bb.org.bd pdf_url rows: %s", exc)

    try:
        res_null = (
            supabase.table("circulars")
            .delete()
            .is_("pdf_url", "null")
            .execute()
        )
        deleted += len(res_null.data or [])
    except Exception as exc:
        logger.warning("Cleanup failed deleting null pdf_url rows: %s", exc)

    logger.info("Supabase self-healing cleanup removed %d corrupted row(s).", deleted)
    return deleted


def sync_circulars(
    departments: Iterable[str],
    *,
    start_year: int = date.today().year,
    end_year: int = date.today().year,
    dry_run: bool = False,
) -> int:
    allowed = {d.upper() for d in departments if d.upper() in SUPPORTED_DEPARTMENTS}
    is_backfill = start_year < end_year
    # Backfill mode captures ALL circulars across start_year..end_year without artificial truncation
    max_total = (
        None if is_backfill else max(40, MAX_CIRCULARS_PER_DEPT * max(1, len(allowed)))
    )

    supabase = None if dry_run else get_supabase_client()
    if not dry_run and supabase is not None:
        cleanup_corrupted_circulars(supabase)

    existing_by_no = (
        {} if dry_run or supabase is None else fetch_existing_circular_map(supabase)
    )
    logger.info("Loaded %d existing circulars from Supabase.", len(existing_by_no))

    inserted = 0
    links_total = 0

    with get_http_client() as http_client:
        logger.info(
            "Fetching BB circulars (%d–%d): %s",
            start_year,
            end_year,
            BB_CIRCULARS_URL,
        )
        items = fetch_listing_for_window(
            http_client,
            start_year=start_year,
            end_year=end_year,
            departments=allowed,
            max_items=max_total,
        )
        logger.info("Parsed %d total circular rows for %d–%d.", len(items), start_year, end_year)

        pending_new = [
            item
            for item in items
            if item.circular_no.strip().lower() not in existing_by_no
        ]
        logger.info("New un-synced circulars to upsert: %d", len(pending_new))

        if dry_run:
            for item in pending_new[:50]:
                logger.info(
                    "[DRY-RUN] %s | %s | %s | %s | pdf=%s",
                    item.issue_date,
                    item.department,
                    item.circular_no,
                    item.title[:80],
                    item.source_pdf_url,
                )
            return len(pending_new)

        assert supabase is not None
        # Inspect full PDF bytes only for the newest 5 circulars during bulk
        # backfill (or 15 during normal sync) so 2010-2026 backfill finishes fast.
        pdf_inspect_budget = 5 if is_backfill else 15
        batch_payloads: list[dict] = []
        pending_refs: list[tuple[str, list[DetectedReference]]] = []

        def flush_batch() -> None:
            nonlocal inserted
            valid_batch = [
                row
                for row in batch_payloads
                if is_valid_circular_payload(
                    str(row.get("title", "")), str(row.get("pdf_url", ""))
                )
            ]
            skipped = len(batch_payloads) - len(valid_batch)
            if skipped > 0:
                logger.warning("Pre-upsert guard skipped %d invalid circular payload(s).", skipped)
            if not valid_batch:
                batch_payloads.clear()
                return
            try:
                res = (
                    supabase.table("circulars")
                    .upsert(valid_batch, on_conflict="circular_no")
                    .execute()
                )
                for row in (res.data or []):
                    no_k = str(row.get("circular_no", "")).strip().lower()
                    if no_k:
                        existing_by_no[no_k] = row
                inserted += len(valid_batch)
            except Exception as exc:
                logger.error("Batch upsert error (%d items): %s", len(valid_batch), exc)
            finally:
                batch_payloads.clear()

        for idx, item in enumerate(pending_new):
            pdf_text = ""
            size_kb: int | None = None
            if idx < pdf_inspect_budget:
                try:
                    pdf_bytes = download_pdf(http_client, item.source_pdf_url)
                    if pdf_bytes.startswith(b"%PDF"):
                        size_kb = max(1, round(len(pdf_bytes) / 1024))
                        pdf_text = extract_pdf_text(pdf_bytes)
                except Exception as pdf_exc:
                    logger.debug("Optional PDF text fetch skipped (%s): %s", item.source_pdf_url, pdf_exc)

            final_title = item.title
            if not is_valid_circular_payload(final_title, item.source_pdf_url):
                candidate = extract_title_from_text(pdf_text)
                if is_valid_circular_payload(candidate, item.source_pdf_url):
                    final_title = candidate
            if not is_valid_circular_payload(final_title, item.source_pdf_url):
                logger.warning(
                    "Skipping invalid scraped circular (%s): title='%s', pdf_url='%s'",
                    item.circular_no,
                    final_title,
                    item.source_pdf_url,
                )
                continue

            refs = detect_circular_references(
                final_title,
                pdf_text,
                item.circular_no,
                allow_ai=bool(pdf_text),
            )
            if refs:
                pending_refs.append((item.circular_no.strip().lower(), refs))

            batch_payloads.append(
                {
                    "circular_no": item.circular_no,
                    "department": item.department,
                    "title": final_title[:280],
                    "issue_date": item.issue_date.isoformat(),
                    "effective_date": item.issue_date.isoformat(),
                    "deadline_date": (
                        item.deadline_date.isoformat()
                        if item.deadline_date
                        else None
                    ),
                    "status": item.status,
                    "is_master": item.is_master,
                    "pdf_url": item.source_pdf_url,
                    "pdf_size_kb": size_kb,
                    "tags": infer_tags(final_title, item.department),
                }
            )
            if len(batch_payloads) >= 50:
                flush_batch()

        flush_batch()

        for no_key, refs in pending_refs:
            child_row = existing_by_no.get(no_key)
            if child_row and child_row.get("id"):
                links_total += apply_detected_references(
                    supabase, child_row, refs, existing_by_no
                )

    logger.info(
        "Circulars sync finished. Upserted records: %d, Reference links created: %d",
        inserted,
        links_total,
    )
    return inserted


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scrape Bangladesh Bank circulars (with 2010–2026 backfill) into Supabase."
    )
    parser.add_argument(
        "--departments",
        nargs="+",
        default=list(SUPPORTED_DEPARTMENTS),
        help="Department codes to include (default: all supported).",
    )
    parser.add_argument(
        "--start-year",
        type=int,
        default=date.today().year,
        help="Start year for circular backfill (e.g., --start-year 2010).",
    )
    parser.add_argument(
        "--end-year",
        type=int,
        default=date.today().year,
        help="End year for circular backfill (default: current year).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Parse and log results without writing to Supabase.",
    )
    parser.add_argument(
        "--cleanup-only",
        action="store_true",
        help="Only run Supabase cleanup for corrupted rows without scraping.",
    )
    args = parser.parse_args()
    if args.cleanup_only:
        cleanup_corrupted_circulars(get_supabase_client())
        return
    sync_circulars(
        args.departments,
        start_year=args.start_year,
        end_year=args.end_year,
        dry_run=args.dry_run,
    )


if __name__ == "__main__":
    main()
