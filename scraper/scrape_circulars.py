"""Scrape latest Bangladesh Bank circulars, upload PDFs, and upsert metadata.

Targets `public.circulars` and the `circular-pdfs` Supabase Storage bucket
defined in `supabase/schema.sql`.

Live `bb.org.bd/en/index.php/mediaroom/circular` table layout:
- col 0: Date (e.g., `23/12/26`)
- col 1: Department + Circular No + Subject / Title
         (e.g., `BRPD-1 Circular Letter No. 43: Special policy support...`)
- col 2: English PDF link (`Download` or `Not Available`)
- col 3: Bangla PDF link (`Download` or `Not Available`)

Usage:
    python scrape_circulars.py
    python scrape_circulars.py --dry-run
    python scrape_circulars.py --departments BRPD FEID DOS
"""

from __future__ import annotations

import argparse
import io
import logging
import re
from dataclasses import dataclass, field
from datetime import date, datetime
from pathlib import Path
from typing import Iterable
from urllib.parse import urljoin, urlparse

import httpx
from bs4 import BeautifulSoup
from supabase import Client

from config import (
    BB_BASE_URL,
    MAX_CIRCULARS_PER_DEPT,
    STORAGE_BUCKET,
    get_http_client,
    get_supabase_client,
)

logger = logging.getLogger("scrape_circulars")

try:
    from pypdf import PdfReader
except ImportError:  # pragma: no cover - optional dependency
    PdfReader = None  # type: ignore[assignment]

BB_CIRCULARS_URL = f"{BB_BASE_URL}/en/index.php/mediaroom/circular"

# Supported department buckets in our app/schema.
SUPPORTED_DEPARTMENTS: tuple[str, ...] = (
    "BRPD",
    "FEID",
    "DOS",
    "DFIM",
    "PSD",
    "SMESPD",
    "ACD",
)

# Maps BB prefix codes (e.g. BRPD-1, FEPD, MPD) onto our app's department codes.
DEPARTMENT_ALIASES: dict[str, str] = {
    "BRPD": "BRPD",
    "FEID": "FEID",
    "FEPD": "FEID",
    "FRTMD": "FEID",
    "DOS": "DOS",
    "DBI": "DOS",
    "DFIM": "DFIM",
    "PSD": "PSD",
    "SMESPD": "SMESPD",
    "SME": "SMESPD",
    "ACD": "ACD",
    "SFD": "BRPD",
    "DMD": "DOS",
    "MPD": "BRPD",
    "BFIU": "DOS",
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
class ScrapedCircular:
    circular_no: str
    department: str
    title: str
    issue_date: date
    source_pdf_url: str
    status: str = "active"
    deadline_date: date | None = None
    tags: list[str] = field(default_factory=list)


def slugify_storage_path(department: str, circular_no: str, issue_date: date) -> str:
    """Create a deterministic, URL-safe path inside the `circular-pdfs` bucket."""
    safe_no = re.sub(r"[^a-z0-9]+", "_", circular_no.lower()).strip("_")
    return f"{department.lower()}/{issue_date.year}/{safe_no}.pdf"


def parse_bb_date(raw: str) -> date:
    """Parse common date strings published on bb.org.bd (including `23/12/26`)."""
    cleaned = " ".join(raw.replace(",", " ").replace(".", "/").split())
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
            return datetime.strptime(cleaned, fmt).date()
        except ValueError:
            continue
    # Try extracting a dd/mm/yy(yy) date embedded in text
    hit = re.search(r"(\d{1,2}/\d{1,2}/\d{2,4})", cleaned)
    if hit:
        token = hit.group(1)
        for fmt in ("%d/%m/%y", "%d/%m/%Y"):
            try:
                return datetime.strptime(token, fmt).date()
            except ValueError:
                continue
    return date.today()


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
    if department not in matched:
        matched.insert(0, department)
    return matched[:6]


def infer_status(title: str) -> str:
    lower = title.lower()
    if "supersed" in lower:
        return "superseded"
    if "amend" in lower or "revis" in lower or "modif" in lower or "re-fix" in lower:
        return "amended"
    return "active"


def is_invalid_title(text: str) -> bool:
    cleaned = " ".join(text.split()).strip(" :–—-").lower()
    return cleaned in INVALID_TITLES or len(cleaned) < 5


def split_circular_no_and_title(
    description: str,
    department: str,
    issue_date: date,
    source_pdf_url: str,
) -> tuple[str, str]:
    """Split `BRPD-1 Circular Letter No. 43: Special policy support...` cleanly."""
    clean = " ".join(description.split()).strip()

    # Pattern 1: "<DEPT/CODE> Circular [Letter] No. <N>[: -] <Subject>"
    match = re.match(
        r"^([A-Za-z0-9\-&/ ]{2,20}Circular(?:\s+Letter)?\s+No\.?\s*[\dA-Za-z\-/]+)\s*[:\-–—]?\s*(.*)$",
        clean,
        re.IGNORECASE,
    )
    if match:
        circ_no = " ".join(match.group(1).split())
        subject = " ".join(match.group(2).split()).strip(" :–—-")
        if not is_invalid_title(subject):
            return circ_no, subject[:280]
        return circ_no, ""

    # Pattern 2: Embedded Circular No. anywhere in text
    embedded = re.search(
        r"([A-Za-z]{2,8}(?:-\d+)?\s+Circular(?:\s+Letter)?\s+No\.?\s*[\dA-Za-z\-/]+)",
        clean,
        re.IGNORECASE,
    )
    if embedded:
        circ_no = " ".join(embedded.group(1).split())
        subject = clean.replace(embedded.group(1), "").strip(" :–—-")
        return circ_no, ("" if is_invalid_title(subject) else subject[:280])

    # Fallback: use filename stem so unique rows never collapse onto generic date-only keys
    stem = Path(urlparse(source_pdf_url).path).stem
    readable_stem = re.sub(r"[_\-]+", " ", stem).strip()
    short_id = readable_stem[-16:].upper() if readable_stem else issue_date.strftime("%d%m%y")
    circ_no = f"{department} Circular ({short_id})"
    subject = "" if is_invalid_title(clean) else clean[:280]
    return circ_no, subject


def extract_title_from_pdf(pdf_bytes: bytes) -> str:
    """Fallback subject extraction from first page of PDF when HTML title is empty."""
    if PdfReader is None:
        return ""
    try:
        reader = PdfReader(io.BytesIO(pdf_bytes))
        if not reader.pages:
            return ""
        text = reader.pages[0].extract_text() or ""
        # Prefer explicit Subject: line
        subj = re.search(
            r"Subject\s*[:\-]\s*(.+?)(?:\n\s*\n|Dear\s+Sir|Please\s+refer|1\.|$)",
            text,
            re.IGNORECASE | re.DOTALL,
        )
        if subj:
            candidate = " ".join(subj.group(1).split())
            if not is_invalid_title(candidate):
                return candidate[:240]
        # Otherwise pick first substantive line
        for line in text.splitlines():
            clean = " ".join(line.split())
            if len(clean) >= 24 and not is_invalid_title(clean) and "bangladesh bank" not in clean.lower():
                return clean[:240]
    except Exception:
        pass
    return ""


def parse_circular_listing(
    html: str,
    allowed_departments: set[str] | None = None,
    max_items: int = 40,
) -> list[ScrapedCircular]:
    """Parse real columns from `bb.org.bd/en/index.php/mediaroom/circular`."""
    soup = BeautifulSoup(html, "lxml")
    results: list[ScrapedCircular] = []
    seen_urls: set[str] = set()

    for row in soup.select("table tr"):
        pdf_links = row.select('a[href$=".pdf"], a[href*=".pdf?"]')
        if not pdf_links:
            continue

        tds = row.find_all("td")
        if len(tds) < 2:
            continue

        cells = [" ".join(td.get_text(" ", strip=True).split()) for td in tds]

        # Detect which cell contains the date and which contains the subject/title.
        date_text = cells[0]
        title_cell_text = ""

        # Standard layout: [Date, Title/Desc, English PDF, Bangla PDF]
        if len(cells) >= 3 and not is_invalid_title(cells[1]):
            title_cell_text = cells[1]
        else:
            # Fallback: pick the longest cell that is NOT "Download"/"Not Available"/a date
            candidates = [
                c
                for c in cells[1:]
                if not is_invalid_title(c)
                and not re.fullmatch(r"\d{1,2}/\d{1,2}/\d{2,4}", c)
            ]
            if candidates:
                title_cell_text = max(candidates, key=len)

        # Prefer English PDF link (usually first link or in column 2)
        chosen_href = str(pdf_links[0]["href"])
        source_pdf_url = urljoin(BB_BASE_URL, chosen_href)
        if source_pdf_url in seen_urls:
            continue
        seen_urls.add(source_pdf_url)

        issue_date = parse_bb_date(date_text)
        department = infer_department(title_cell_text, source_pdf_url)

        if allowed_departments and department not in allowed_departments:
            continue

        circular_no, title = split_circular_no_and_title(
            title_cell_text, department, issue_date, source_pdf_url
        )

        results.append(
            ScrapedCircular(
                circular_no=circular_no,
                department=department,
                title=title,  # May be empty -> filled via PDF text or filename before insert
                issue_date=issue_date,
                source_pdf_url=source_pdf_url,
                status=infer_status(title or title_cell_text),
                tags=infer_tags(title or title_cell_text, department),
            )
        )

        if len(results) >= max_items:
            break

    return results


def fetch_existing_circular_nos(client: Client) -> set[str]:
    """Return already-ingested `circular_no` values to skip duplicate uploads."""
    response = client.table("circulars").select("circular_no").execute()
    return {row["circular_no"] for row in (response.data or [])}


def download_pdf(http_client: httpx.Client, url: str) -> bytes:
    response = http_client.get(url)
    response.raise_for_status()
    data = response.content
    if not data.startswith(b"%PDF"):
        logger.warning("URL did not return a standard %%PDF header: %s", url)
    return data


def upload_pdf_to_storage(
    client: Client, storage_path: str, pdf_bytes: bytes
) -> str:
    bucket = client.storage.from_(STORAGE_BUCKET)
    bucket.upload(
        path=storage_path,
        file=pdf_bytes,
        file_options={"content-type": "application/pdf", "upsert": "true"},
    )
    return bucket.get_public_url(storage_path)


def sync_circulars(
    departments: Iterable[str],
    *,
    dry_run: bool = False,
) -> int:
    allowed = {d.upper() for d in departments if d.upper() in SUPPORTED_DEPARTMENTS}
    max_total = max(25, MAX_CIRCULARS_PER_DEPT * max(1, len(allowed)))

    supabase = None if dry_run else get_supabase_client()
    existing_nos = (
        set() if dry_run or supabase is None else fetch_existing_circular_nos(supabase)
    )
    logger.info("Loaded %d existing circulars from Supabase.", len(existing_nos))

    inserted = 0
    with get_http_client() as http_client:
        logger.info("Fetching Bangladesh Bank circulars: %s", BB_CIRCULARS_URL)
        resp = http_client.get(BB_CIRCULARS_URL)
        resp.raise_for_status()
        items = parse_circular_listing(
            resp.text,
            allowed_departments=allowed or None,
            max_items=max_total,
        )
        logger.info("Parsed %d real circular rows from table.", len(items))

        for item in items:
            if item.circular_no in existing_nos:
                logger.debug("Skipping existing: %s", item.circular_no)
                continue

            if dry_run:
                logger.info(
                    "[DRY-RUN] %s | %s | %s | %s",
                    item.issue_date,
                    item.department,
                    item.circular_no,
                    item.title or "(title from PDF)",
                )
                inserted += 1
                continue

            try:
                assert supabase is not None
                pdf_bytes = download_pdf(http_client, item.source_pdf_url)

                final_title = item.title
                if is_invalid_title(final_title):
                    final_title = extract_title_from_pdf(pdf_bytes)
                if is_invalid_title(final_title):
                    stem = Path(urlparse(item.source_pdf_url).path).stem
                    final_title = f"{item.circular_no} ({re.sub(r'[_\\-]+', ' ', stem).strip()})"

                # Final hard guard: never persist "Download"
                if is_invalid_title(final_title):
                    logger.warning("Skipping row with unusable title: %s", item.source_pdf_url)
                    continue

                storage_path = slugify_storage_path(
                    item.department, item.circular_no, item.issue_date
                )
                public_pdf_url = upload_pdf_to_storage(
                    supabase, storage_path, pdf_bytes
                )
                size_kb = max(1, round(len(pdf_bytes) / 1024))

                payload = {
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
                    "status": infer_status(final_title),
                    "pdf_url": public_pdf_url,
                    "pdf_size_kb": size_kb,
                    "tags": infer_tags(final_title, item.department),
                }
                supabase.table("circulars").upsert(
                    payload, on_conflict="circular_no"
                ).execute()
                existing_nos.add(item.circular_no)
                inserted += 1
                logger.info(
                    "Upserted %s | %s (%d KB)",
                    item.circular_no,
                    final_title[:70],
                    size_kb,
                )
            except Exception as exc:
                logger.error(
                    "Failed ingesting %s (%s): %s",
                    item.circular_no,
                    item.source_pdf_url,
                    exc,
                )

    logger.info("Circulars sync finished. New records: %d", inserted)
    return inserted


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scrape Bangladesh Bank circulars into Supabase."
    )
    parser.add_argument(
        "--departments",
        nargs="+",
        default=list(SUPPORTED_DEPARTMENTS),
        help="Department codes to include (default: all supported).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Parse and log results without uploading PDFs or writing to Supabase.",
    )
    args = parser.parse_args()
    sync_circulars(args.departments, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
