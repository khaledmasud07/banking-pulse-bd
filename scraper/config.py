"""Shared configuration and Supabase client factory for Banking Pulse scrapers."""

from __future__ import annotations

import logging
import os
from pathlib import Path
from typing import Final

import httpx
from dotenv import load_dotenv
from supabase import Client, create_client

# Load scraper/.env if present (local dev); GitHub Actions injects env vars directly.
load_dotenv(Path(__file__).resolve().parent / ".env")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)-7s | %(name)s | %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)

SUPABASE_URL: Final[str] = os.getenv("SUPABASE_URL", "").strip()
SUPABASE_SERVICE_ROLE_KEY: Final[str] = os.getenv(
    "SUPABASE_SERVICE_ROLE_KEY", ""
).strip()
GEMINI_API_KEY: Final[str] = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL: Final[str] = os.getenv("GEMINI_MODEL", "gemini-3.1-flash-lite").strip()
STORAGE_BUCKET: Final[str] = os.getenv("STORAGE_BUCKET", "circular-pdfs").strip()
REQUEST_TIMEOUT_SECONDS: Final[float] = float(
    os.getenv("REQUEST_TIMEOUT_SECONDS", "30")
)
MAX_CIRCULARS_PER_DEPT: Final[int] = int(
    os.getenv("MAX_CIRCULARS_PER_DEPT", "10")
)
MAX_SUMMARIES_PER_RUN: Final[int] = int(
    os.getenv("MAX_SUMMARIES_PER_RUN", "10")
)

DEFAULT_HEADERS: Final[dict[str, str]] = {
    "User-Agent": (
        "Mozilla/5.0 (compatible; BankingPulseBD-Sync/1.0; "
        "+https://github.com/banking-pulse-bd)"
    ),
    "Accept-Language": "en-US,en;q=0.9,bn;q=0.8",
}

BB_BASE_URL: Final[str] = "https://www.bb.org.bd"


def get_supabase_client() -> Client:
    """Create a service-role Supabase client that bypasses RLS for ingestion."""
    if not SUPABASE_URL or not SUPABASE_SERVICE_ROLE_KEY:
        raise RuntimeError(
            "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY. "
            "Set them in scraper/.env or GitHub Actions Secrets."
        )
    return create_client(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)


def get_http_client() -> httpx.Client:
    """Return a configured httpx client with timeouts and redirect handling."""
    return httpx.Client(
        headers=DEFAULT_HEADERS,
        timeout=REQUEST_TIMEOUT_SECONDS,
        follow_redirects=True,
    )
