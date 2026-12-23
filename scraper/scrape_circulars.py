"""Scrape latest Bangladesh Bank circulars, upload PDFs, and upsert metadata.

Targets `public.circulars` and the `circular-pdfs` Supabase Storage bucket
defined in `supabase/schema.sql`.

Usage:
    python scrape_circulars.py
    python scrape_circulars.py --dry-run
    python scrape_circulars.py --departments BRPD FEID
"""

from __future__ import annotations

import argparse
import logging
import re
from dataclasses import dataclass, field
from datetime import date, datetime
from typing import Iterable
from urllib.parse import urljoin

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

# Official Bangladesh Bank department circular listing pages.
# Verify selectors periodically if bb.org.bd updates its page layout.
DEPARTMENT_ENDPOINTS: dict[str, str] = {
    "BRPD": f"{BB_BASE_URL}/en/index.php/mediaroom/circular?dep=brpd",
    "FEID": f"{BB_BASE_URL}/en/index.php/mediaroom/circular?dep=feid",
    "DOS": f"{BB_BASE_URL}/en/index.php/mediaroom/circular?dep=dos",
    "DFIM": f"{BB_BASE_URL}/en/index.php/mediaroom/circular?dep=dfim",
    "PSD": f"{BB_BASE_URL}/en/index.php/mediaroom/circular?dep=psd",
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
    """Parse common date strings published on Bangladesh Bank circular tables."""
    cleaned = " ".join(raw.replace(",", " ").split())
    for fmt in (
        "%b %d %Y",
        "%B %d %Y",
        "%d %b %Y",
        "%d %B %Y",
        "%d/%m/%Y",
        "%Y-%m-%d",
        "%d-%m-%Y",
    ):
        try:
            return datetime.strptime(cleaned, fmt).date()
        except ValueError:
            continue
    return date.today()


def infer_tags(title: str, department: str) -> list[str]:
    """Extract lightweight search tags from circular title and department."""
    lower = title.lower()
    matched = [tag for tag in KEYWORD_TAGS if tag.lower() in lower]
    if department not in matched:
        matched.insert(0, department)
    return matched[:6]


def infer_status(title: str) -> str:
    lower = title.lower()
    if "supersed" in lower:
        return "superseded"
    if "amend" in lower or "revis" in lower or "modif" in lower:
        return "amended"
    return "active"


def parse_circular_listing(html: str, department: str) -> list[ScrapedCircular]:
    """Parse circular rows from a Bangladesh Bank department listing page."""
    soup = BeautifulSoup(html, "lxml")
    results: list[ScrapedCircular] = []

    for row in soup.select("table tr"):
        pdf_link = row.select_one('a[href$=".pdf"], a[href*=".pdf?"]')
        if not pdf_link or not pdf_link.get("href"):
            continue

        cells = [" ".join(td.get_text(" ", strip=True).split()) for td in row.find_all("td")]
        if len(cells) < 2:
            continue

        # Typical bb.org.bd columns: [Date, Circular No / Title + PDF link]
        raw_date = cells[0]
        raw_title = " ".join(pdf_link.get_text(" ", strip=True).split()) or cells[1]
        combined_text = " ".join(cells[1:])

        no_match = re.search(
            rf"({department}\s+Circular(?:\s+Letter)?\s+No\.?\s*\d+)",
            combined_text,
            re.IGNORECASE,
        )
        circular_no = (
            no_match.group(1)
            if no_match
            else f"{department} Circular ({raw_date})"
        )

        source_pdf_url = urljoin(BB_BASE_URL, str(pdf_link["href"]))
        results.append(
            ScrapedCircular(
                circular_no=circular_no.strip(),
                department=department,
                title=raw_title[:280],
                issue_date=parse_bb_date(raw_date),
                source_pdf_url=source_pdf_url,
                status=infer_status(raw_title),
                tags=infer_tags(raw_title, department),
            )
        )

        if len(results) >= MAX_CIRCULARS_PER_DEPT:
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
    """Upload PDF bytes to Supabase Storage and return the public URL."""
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
    supabase = None if dry_run else get_supabase_client()
    existing_nos = (
        set() if dry_run or supabase is None else fetch_existing_circular_nos(supabase)
    )
    logger.info("Loaded %d existing circulars from Supabase.", len(existing_nos))

    inserted = 0
    with get_http_client() as http_client:
        for dept in departments:
            dept_code = dept.upper()
            url = DEPARTMENT_ENDPOINTS.get(dept_code)
            if not url:
                logger.warning("Skipping unsupported department: %s", dept_code)
                continue

            try:
                logger.info("Fetching %s circulars: %s", dept_code, url)
                resp = http_client.get(url)
                resp.raise_for_status()
                items = parse_circular_listing(resp.text, dept_code)
                logger.info("Parsed %d rows for %s.", len(items), dept_code)
            except Exception as exc:
                logger.error("Failed to fetch/parse %s: %s", dept_code, exc)
                continue

            for item in items:
                if item.circular_no in existing_nos:
                    logger.debug("Skipping existing: %s", item.circular_no)
                    continue

                if dry_run:
                    logger.info(
                        "[DRY-RUN] Would ingest %s | %s | %s",
                        item.department,
                        item.circular_no,
                        item.source_pdf_url,
                    )
                    inserted += 1
                    continue

                try:
                    assert supabase is not None
                    pdf_bytes = download_pdf(http_client, item.source_pdf_url)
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
                        "title": item.title,
                        "issue_date": item.issue_date.isoformat(),
                        "effective_date": item.issue_date.isoformat(),
                        "deadline_date": (
                            item.deadline_date.isoformat()
                            if item.deadline_date
                            else None
                        ),
                        "status": item.status,
                        "pdf_url": public_pdf_url,
                        "pdf_size_kb": size_kb,
                        "tags": item.tags,
                    }
                    supabase.table("circulars").upsert(
                        payload, on_conflict="circular_no"
                    ).execute()
                    existing_nos.add(item.circular_no)
                    inserted += 1
                    logger.info(
                        "Upserted %s (%d KB) -> %s",
                        item.circular_no,
                        size_kb,
                        public_pdf_url,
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
        default=list(DEPARTMENT_ENDPOINTS.keys()),
        help="Department codes to sync (default: BRPD FEID DOS DFIM PSD).",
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
