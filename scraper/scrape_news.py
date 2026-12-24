"""Scrape live Bangla & English banking/economy news into `public.news_articles`.

Sources (RSS first, clean HTML fallback):
- Prothom Alo (বাংলা অর্থনীতি)
- Prothom Alo English (Business)
- The Daily Star (Business / Economy)
- The Business Standard (Economy / Banking)
- The Financial Express BD (Economy / Banking)
- Bonik Barta (বাংলা)
- Samakal (বাংলা অর্থনীতি)

Deduplicates by normalized title & URL and keeps clean Unicode Bangla/English
text in `content_markdown` for the native in-app reader.

Usage:
    python scrape_news.py
    python scrape_news.py --dry-run
    python scrape_news.py --limit 30
"""

from __future__ import annotations

import argparse
import html as html_lib
import logging
import math
import re
from dataclasses import dataclass
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from urllib.parse import urljoin

import httpx
from bs4 import BeautifulSoup

from config import get_http_client, get_supabase_client

logger = logging.getLogger("scrape_news")

try:
    import feedparser
except ImportError:  # pragma: no cover - optional if not yet installed
    feedparser = None  # type: ignore[assignment]


@dataclass(slots=True)
class NewsSource:
    name: str
    url: str
    kind: str  # 'rss' | 'html'
    filter_keywords: bool = True
    max_items: int = 8


SOURCES: tuple[NewsSource, ...] = (
    NewsSource(
        name="প্রথম আলো",
        url="https://www.prothomalo.com/feed/",
        kind="rss",
        filter_keywords=True,
        max_items=8,
    ),
    NewsSource(
        name="Prothom Alo English",
        url="https://en.prothomalo.com/feed/",
        kind="rss",
        filter_keywords=True,
        max_items=6,
    ),
    NewsSource(
        name="The Daily Star",
        url="https://www.thedailystar.net/frontpage/rss.xml",
        kind="rss",
        filter_keywords=True,
        max_items=6,
    ),
    NewsSource(
        name="The Business Standard",
        url="https://www.tbsnews.net/economy/banking",
        kind="html",
        filter_keywords=False,
        max_items=8,
    ),
    NewsSource(
        name="The Financial Express",
        url="https://thefinancialexpress.com.bd/economy",
        kind="html",
        filter_keywords=False,
        max_items=8,
    ),
    NewsSource(
        name="বণিক বার্তা",
        url="https://bonikbarta.com/bangladesh",
        kind="html",
        filter_keywords=True,
        max_items=6,
    ),
    NewsSource(
        name="সমকাল",
        url="https://samakal.com/economics",
        kind="html",
        filter_keywords=False,
        max_items=6,
    ),
)

# English & Bangla keywords to keep banking/economy relevance tight on general feeds.
BANKING_KEYWORDS: tuple[str, ...] = (
    "bank",
    "bangladesh bank",
    "bb ",
    "central bank",
    "repo",
    "inflation",
    "forex",
    "reserve",
    "remittance",
    "dollar",
    "taka",
    "npl",
    "loan",
    "credit",
    "deposit",
    "interest rate",
    "treasury",
    "t-bill",
    "bond",
    "lc ",
    "import",
    "export",
    "economy",
    "economic",
    "finance",
    "financial",
    "mfs",
    "bkash",
    "nagad",
    "imf",
    "gdp",
    "budget",
    "tax",
    "stock",
    "dse",
    "capital market",
    # Bangla keywords
    "ব্যাংক",
    "বাংলাদেশ ব্যাংক",
    "মুদ্রানীতি",
    "মূল্যস্ফীতি",
    "রেমিট্যান্স",
    "রিজার্ভ",
    "ডলার",
    "টাকা",
    "ঋণ",
    "খেলাপি",
    "আমানত",
    "সুদহার",
    "সুদের হার",
    "এলসি",
    "আমদানি",
    "রপ্তানি",
    "অর্থনীতি",
    "অর্থনৈতিক",
    "বাজেট",
    "শেয়ারবাজার",
    "পুঁজিবাজার",
    "ট্রেজারি",
    "বন্ড",
    "আইএমএফ",
    "বিকাশ",
    "নগদ",
    "এমএফএস",
    "রাজস্ব",
)


@dataclass(slots=True)
class ScrapedArticle:
    title: str
    category: str
    source_name: str
    url: str
    published_at: datetime
    read_time_minutes: int
    content_markdown: str


def _normalize_key(text: str) -> str:
    return re.sub(r"\s+", " ", text.strip().lower())


def _is_relevant(text: str) -> bool:
    lower = f" {text.lower()} "
    return any(kw in lower for kw in BANKING_KEYWORDS)


def _strip_html(raw: str) -> str:
    if not raw:
        return ""
    soup = BeautifulSoup(html_lib.unescape(raw), "lxml")
    for tag in soup(["script", "style", "noscript"]):
        tag.decompose()
    return " ".join(soup.get_text(" ", strip=True).split())


def _infer_category(text: str) -> str:
    lower = text.lower()
    if any(k in lower for k in ("remittance", "forex", "reserve", "dollar", "lc ", "রিজার্ভ", "রেমিট্যান্স", "ডলার", "এলসি")):
        return "Forex"
    if any(k in lower for k in ("repo", "inflation", "monetary", "t-bill", "treasury", "সুদ", "মুদ্রানীতি", "মূল্যস্ফীতি")):
        return "Monetary Policy"
    if any(k in lower for k in ("mfs", "qr", "bkash", "nagad", "digital payment", "বিকাশ", "নগদ", "এমএফএস")):
        return "Digital Payments"
    if any(k in lower for k in ("sme", "cmsme", "agri", "এসএমই", "কৃষি")):
        return "SME & Credit"
    return "Banking Regulation"


def _parse_datetime(raw: str | None) -> datetime:
    if not raw:
        return datetime.now(timezone.utc)
    try:
        dt = parsedate_to_datetime(raw)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except Exception:
        pass
    try:
        dt = datetime.fromisoformat(raw.replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except Exception:
        return datetime.now(timezone.utc)


def _estimate_read_time(text: str) -> int:
    words = max(1, len(text.split()))
    return max(2, min(8, math.ceil(words / 180)))


def _fetch_article_body(client: httpx.Client, url: str) -> str:
    """Fetch clean leading paragraphs from an article URL."""
    try:
        resp = client.get(url, timeout=15.0)
        resp.raise_for_status()
        soup = BeautifulSoup(resp.text, "lxml")
        for tag in soup(["script", "style", "nav", "header", "footer", "aside", "form"]):
            tag.decompose()

        paragraphs: list[str] = []
        root = soup.find("article") or soup.find("main") or soup
        for p in root.find_all("p"):
            txt = " ".join(p.get_text(" ", strip=True).split())
            if len(txt) >= 45:
                paragraphs.append(txt)
            if len(paragraphs) >= 6:
                break
        return "\n\n".join(paragraphs)
    except Exception:
        return ""


def fetch_rss_source(client: httpx.Client, source: NewsSource) -> list[ScrapedArticle]:
    if feedparser is None:
        logger.warning("feedparser not installed; skipping RSS source %s", source.name)
        return []
    try:
        resp = client.get(source.url, timeout=20.0)
        resp.raise_for_status()
        parsed = feedparser.parse(resp.content)
        articles: list[ScrapedArticle] = []

        for entry in parsed.entries:
            title = _strip_html(str(entry.get("title", "")))
            link = str(entry.get("link", "")).strip()
            summary = _strip_html(
                str(entry.get("summary") or entry.get("description") or "")
            )
            if not title or len(title) < 12 or not link:
                continue
            if source.filter_keywords and not _is_relevant(f"{title} {summary}"):
                continue

            pub_raw = entry.get("published") or entry.get("updated")
            published_at = _parse_datetime(str(pub_raw) if pub_raw else None)

            body = summary
            if len(body) < 160:
                fetched = _fetch_article_body(client, link)
                if len(fetched) > len(body):
                    body = fetched
            if not body:
                body = title

            content_md = f"{body}\n\nSource: {source.name}\nOriginal link: {link}"
            articles.append(
                ScrapedArticle(
                    title=title[:220],
                    category=_infer_category(f"{title} {summary}"),
                    source_name=source.name,
                    url=link,
                    published_at=published_at,
                    read_time_minutes=_estimate_read_time(content_md),
                    content_markdown=content_md,
                )
            )
            if len(articles) >= source.max_items:
                break
        return articles
    except Exception as exc:
        logger.warning("RSS fetch skipped for %s (%s): %s", source.name, source.url, exc)
        return []


def fetch_html_source(client: httpx.Client, source: NewsSource) -> list[ScrapedArticle]:
    try:
        resp = client.get(source.url, timeout=20.0)
        resp.raise_for_status()
        soup = BeautifulSoup(resp.text, "lxml")
        for tag in soup(["script", "style", "nav", "footer", "aside"]):
            tag.decompose()

        seen_hrefs: set[str] = set()
        articles: list[ScrapedArticle] = []

        for anchor in soup.find_all("a", href=True):
            href = urljoin(source.url, str(anchor["href"]).strip())
            if href in seen_hrefs or not href.startswith("http"):
                continue
            title = " ".join(anchor.get_text(" ", strip=True).split())
            # Heuristic: real news headlines are >= 28 chars and not nav links.
            if len(title) < 28 or len(title) > 220:
                continue
            if source.filter_keywords and not _is_relevant(title):
                continue

            seen_hrefs.add(href)
            body = _fetch_article_body(client, href)
            if not body:
                body = title

            content_md = f"{body}\n\nSource: {source.name}\nOriginal link: {href}"
            articles.append(
                ScrapedArticle(
                    title=title,
                    category=_infer_category(f"{title} {body[:200]}"),
                    source_name=source.name,
                    url=href,
                    published_at=datetime.now(timezone.utc),
                    read_time_minutes=_estimate_read_time(content_md),
                    content_markdown=content_md,
                )
            )
            if len(articles) >= source.max_items:
                break
        return articles
    except Exception as exc:
        logger.warning("HTML fetch skipped for %s (%s): %s", source.name, source.url, exc)
        return []


def sync_news(*, limit: int = 30, dry_run: bool = False) -> int:
    supabase = None if dry_run else get_supabase_client()
    existing_titles: set[str] = set()
    if supabase is not None:
        rows = supabase.table("news_articles").select("title").execute().data or []
        existing_titles = {_normalize_key(r["title"]) for r in rows if r.get("title")}
    logger.info("Loaded %d existing news titles from Supabase.", len(existing_titles))

    collected: list[ScrapedArticle] = []
    seen_titles = set(existing_titles)
    seen_urls: set[str] = set()

    with get_http_client() as client:
        for source in SOURCES:
            items = (
                fetch_rss_source(client, source)
                if source.kind == "rss"
                else fetch_html_source(client, source)
            )
            logger.info("Source %s returned %d candidates.", source.name, len(items))
            for item in items:
                key = _normalize_key(item.title)
                if key in seen_titles or item.url in seen_urls:
                    continue
                seen_titles.add(key)
                seen_urls.add(item.url)
                collected.append(item)
                if len(collected) >= limit:
                    break
            if len(collected) >= limit:
                break

    inserted = 0
    for article in collected:
        if dry_run:
            logger.info(
                "[DRY-RUN] [%s] %s | %s",
                article.source_name,
                article.category,
                article.title,
            )
            inserted += 1
            continue

        assert supabase is not None
        try:
            supabase.table("news_articles").insert(
                {
                    "title": article.title,
                    "category": article.category,
                    "source_name": article.source_name,
                    "published_at": article.published_at.isoformat(),
                    "read_time_minutes": article.read_time_minutes,
                    "content_markdown": article.content_markdown,
                }
            ).execute()
            inserted += 1
            logger.info("Saved [%s] %s", article.source_name, article.title[:70])
        except Exception as exc:
            logger.error("Failed inserting news '%s': %s", article.title[:50], exc)

    logger.info("News sync finished. New articles saved: %d", inserted)
    return inserted


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scrape live Bangla & English banking news into Supabase."
    )
    parser.add_argument(
        "--limit",
        type=int,
        default=30,
        help="Maximum fresh articles to insert per run.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Parse and log articles without writing to Supabase.",
    )
    args = parser.parse_args()
    sync_news(limit=args.limit, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
