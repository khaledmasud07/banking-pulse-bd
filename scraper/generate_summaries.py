"""Generate cached English & Bangla Gemini AI summaries for new circulars.

Finds rows in `public.circulars` that are missing `'en'` or `'bn'` entries in
`public.circular_ai_summaries`, calls Gemini via the `google-genai` SDK using
structured JSON output, and upserts the results.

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

logger = logging.getLogger("generate_summaries")

try:
    from pypdf import PdfReader
except ImportError:  # pragma: no cover - optional dependency
    PdfReader = None  # type: ignore[assignment]


class SummaryPayload(BaseModel):
    key_takeaways: list[str] = Field(
        description="3 to 4 crisp bullet points explaining policy impact."
    )
    who_it_affects: list[str] = Field(
        description="3 to 4 short tags like 'Scheduled Banks', 'AD Branches'."
    )
    action_required: str = Field(
        description="1-2 sentence concrete compliance action and deadline if any."
    )


def extract_pdf_excerpt(http_client: httpx.Client, pdf_url: str, max_chars: int = 8000) -> str:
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
        else "Respond strictly in concise executive banking English."
    )
    prompt = f"""
You are a senior banking compliance analyst summarizing a Bangladesh Bank circular for bank executives.
{lang_directive}

Circular Number: {circular.get("circular_no")}
Department: {circular.get("department")}
Title: {circular.get("title")}
Issue Date: {circular.get("issue_date")}
Deadline Date: {circular.get("deadline_date") or "None specified"}
Tags: {", ".join(circular.get("tags") or [])}

Extracted PDF Text (may be empty):
{pdf_excerpt or "(No PDF text extracted; summarize accurately from the circular metadata above.)"}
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
                    "[DRY-RUN] Would generate '%s' summary for %s",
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
                supabase.table("circular_ai_summaries").upsert(
                    {
                        "circular_id": circ["id"],
                        "language": lang,
                        "key_takeaways": payload.key_takeaways[:4],
                        "who_it_affects": payload.who_it_affects[:5],
                        "action_required": payload.action_required,
                        "generated_at": datetime.now(timezone.utc).isoformat(),
                    },
                    on_conflict="circular_id,language",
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
        description="Generate missing EN/BN Gemini AI summaries for circulars."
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
