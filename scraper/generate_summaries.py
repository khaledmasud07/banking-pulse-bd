"""Generate rich, banker-grade English & Bangla Gemini AI summaries and
cross-circular reference links for Bangladesh Bank circulars.

Usage:
    python generate_summaries.py
    python generate_summaries.py --dry-run
    python generate_summaries.py --limit 5
"""

from __future__ import annotations

import argparse
import io
import json
import logging
import time
from datetime import datetime, timezone

import httpx
from google import genai
from google.genai import types
from pydantic import BaseModel, Field

from config import (
    GEMINI_API_KEY,
    GEMINI_MODEL,
    MAX_SUMMARIES_PER_RUN,
    get_http_client,
    get_supabase_client,
)
from scrape_circulars import (
    apply_detected_references,
    detect_circular_references,
    fetch_existing_circular_map,
)

logger = logging.getLogger("generate_summaries")

try:
    from pypdf import PdfReader
except ImportError:  # pragma: no cover - optional dependency
    PdfReader = None  # type: ignore[assignment]


class PracticalImpactPayload(BaseModel):
    credit: str = Field(description="Impact on Credit / Loan Administration.")
    treasury: str = Field(description="Impact on Treasury / ALM / Liquidity.")
    forex_ad: str = Field(description="Impact on Forex / Authorized Dealer desks.")
    compliance: str = Field(description="Impact on Compliance / Reporting / Board.")


class SummaryPayload(BaseModel):
    executive_summary: str = Field(
        description="2 to 3 crisp sentences explaining the core directive."
    )
    what_changed: list[str] = Field(
        description="3 to 4 detailed bullet points comparing old vs. new rules where applicable."
    )
    practical_impact: PracticalImpactPayload
    who_it_affects: list[str] = Field(
        description="3 to 5 short tags like 'Scheduled Banks', 'AD Branches'."
    )
    action_items: list[str] = Field(
        description="2 to 3 mandatory compliance action items & deadlines."
    )
    referenced_circulars: list[str] = Field(
        default_factory=list,
        description="List of referenced or superseded circular numbers if mentioned.",
    )


def extract_pdf_excerpt(
    http_client: httpx.Client, pdf_url: str, max_chars: int = 10000
) -> str:
    """Download PDF and extract leading text excerpt when pypdf is available."""
    if PdfReader is None or not pdf_url.startswith("http"):
        return ""
    try:
        resp = http_client.get(pdf_url)
        resp.raise_for_status()
        reader = PdfReader(io.BytesIO(resp.content))
        chunks: list[str] = []
        for page in reader.pages[:6]:
            chunks.append(page.extract_text() or "")
            if sum(len(c) for c in chunks) >= max_chars:
                break
        return "\n".join(chunks)[:max_chars].strip()
    except Exception as exc:
        logger.debug("PDF text extraction skipped for %s: %s", pdf_url, exc)
        return ""


def generate_one_summary(
    ai_client: genai.Client,
    circular: dict,
    language: str,
    pdf_excerpt: str,
) -> SummaryPayload:
    lang_directive = (
        "Respond strictly in professional Bangladeshi banking Bangla (বাংলা)."
        if language == "bn"
        else "Respond strictly in concise, banker-grade executive English."
    )
    prompt = f"""
You are a senior Bangladesh Bank regulatory & compliance analyst briefing bank CXOs, Treasury heads, and Credit committees.
{lang_directive}

Circular Number: {circular.get("circular_no")}
Department: {circular.get("department")}
Title: {circular.get("title")}
Issue Date: {circular.get("issue_date")}
Deadline Date: {circular.get("deadline_date") or "None specified"}
Tags: {", ".join(circular.get("tags") or [])}

Extracted PDF Text (may be empty):
{pdf_excerpt or "(No PDF text extracted; produce a concrete analysis from the circular metadata above.)"}

Produce:
1. executive_summary: 2-3 crisp sentences.
2. what_changed: 3-4 bullets comparing old vs. new rules where applicable.
3. practical_impact: concrete impact notes for credit, treasury, forex_ad, and compliance.
4. who_it_affects: 3-5 short audience tags.
5. action_items: 2-3 mandatory compliance actions and deadlines.
6. referenced_circulars: any older circular numbers amended, superseded, or cited.
""".strip()

    response = ai_client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=SummaryPayload,
            temperature=0.2,
            automatic_function_calling=types.AutomaticFunctionCallingConfig(
                disable=True
            ),
        ),
    )
    if not response.text:
        raise RuntimeError("Empty Gemini response.")
    return SummaryPayload.model_validate(json.loads(response.text))


def sync_summaries(*, limit: int = MAX_SUMMARIES_PER_RUN, dry_run: bool = False) -> int:
    if not GEMINI_API_KEY and not dry_run:
        logger.warning(
            "GEMINI_API_KEY is not set; skipping AI summary generation cleanly."
        )
        return 0

    supabase = get_supabase_client()
    circulars = (
        supabase.table("circulars")
        .select("id, circular_no, department, title, issue_date, deadline_date, pdf_url, tags")
        .order("issue_date", desc=True)
        .execute()
        .data
        or []
    )
    existing_by_no = fetch_existing_circular_map(supabase)
    existing_rows = (
        supabase.table("circular_ai_summaries")
        .select("circular_id, language")
        .execute()
        .data
        or []
    )
    existing_pairs = {(r["circular_id"], r["language"]) for r in existing_rows}

    missing: list[tuple[dict, str]] = []
    for circ in circulars:
        for lang in ("en", "bn"):
            if (circ["id"], lang) not in existing_pairs:
                missing.append((circ, lang))
                if len(missing) >= limit:
                    break
        if len(missing) >= limit:
            break

    if not missing:
        logger.info("All circulars already have cached EN/BN summaries.")
        return 0

    logger.info("Found %d missing (circular, language) summaries.", len(missing))
    ai_client = (
        None
        if dry_run
        else genai.Client(
            api_key=GEMINI_API_KEY,
            http_options=types.HttpOptions(timeout=45_000),
        )
    )
    excerpt_cache: dict[str, str] = {}
    saved = 0

    with get_http_client() as http_client:
        for circ, lang in missing:
            if dry_run:
                logger.info(
                    "[DRY-RUN] Would generate '%s' rich summary for %s",
                    lang,
                    circ["circular_no"],
                )
                saved += 1
                continue

            assert ai_client is not None
            try:
                if circ["id"] not in excerpt_cache:
                    excerpt_cache[circ["id"]] = extract_pdf_excerpt(
                        http_client, circ.get("pdf_url", "")
                    )
                    # Also detect & persist cross-circular references from extracted PDF text
                    refs = detect_circular_references(
                        circ.get("title", ""),
                        excerpt_cache[circ["id"]],
                        circ.get("circular_no", ""),
                    )
                    if refs:
                        apply_detected_references(
                            supabase, circ, refs, existing_by_no
                        )

                payload = None
                for attempt in range(2):
                    try:
                        payload = generate_one_summary(
                            ai_client, circ, lang, excerpt_cache[circ["id"]]
                        )
                        break
                    except Exception as err:
                        if attempt == 0 and ("503" in str(err) or "429" in str(err)):
                            logger.warning(
                                "Retrying '%s' for %s after transient error: %s",
                                lang,
                                circ["circular_no"],
                                err,
                            )
                            time.sleep(3)
                            continue
                        raise

                assert payload is not None
                rich_bundle = {
                    "executive_summary": payload.executive_summary,
                    "what_changed": payload.what_changed[:4],
                    "practical_impact": payload.practical_impact.model_dump(),
                    "action_items": payload.action_items[:3],
                    "referenced_circulars": payload.referenced_circulars[:5],
                }
                row_payload = {
                    "circular_id": circ["id"],
                    "language": lang,
                    "key_takeaways": payload.what_changed[:4],
                    "who_it_affects": payload.who_it_affects[:5],
                    "action_required": "\n".join(payload.action_items[:3]),
                    "rich_summary": rich_bundle,
                    "generated_at": datetime.now(timezone.utc).isoformat(),
                }
                try:
                    supabase.table("circular_ai_summaries").upsert(
                        row_payload, on_conflict="circular_id,language"
                    ).execute()
                except Exception:
                    # Fallback if live DB has not yet added `rich_summary` column
                    row_payload.pop("rich_summary", None)
                    supabase.table("circular_ai_summaries").upsert(
                        row_payload, on_conflict="circular_id,language"
                    ).execute()

                saved += 1
                logger.info("Saved '%s' AI summary for %s", lang, circ["circular_no"])
            except Exception as exc:
                logger.error(
                    "Failed generating '%s' summary for %s: %s",
                    lang,
                    circ["circular_no"],
                    exc,
                )

    logger.info("AI summary generation finished. Saved: %d", saved)
    return saved


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Generate missing EN/BN banker-grade Gemini AI summaries for circulars."
    )
    parser.add_argument(
        "--limit",
        type=int,
        default=MAX_SUMMARIES_PER_RUN,
        help="Maximum (circular, language) pairs to generate per run.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="List missing summaries without calling Gemini or writing to Supabase.",
    )
    args = parser.parse_args()
    sync_summaries(limit=args.limit, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
