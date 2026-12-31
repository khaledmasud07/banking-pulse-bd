"""Pro-grade Bangla & English banking/economy news scraper for `public.news_articles`.

Sources (Google News + Direct RSS / HTML):
- Google News RSS (Bangladesh Bank & Banking EN / BN)
- Prothom Alo (বাংলা অর্থনীতি) & Prothom Alo English
- The Daily Star Business
- The Business Standard (Banking & Economy)
- The Financial Express BD
- Bonik Barta (বাংলা)
- Samakal Economy (বাংলা)
- Share Biz (বাংলা / EN)
- IMF / World Bank Bangladesh

Capabilities:
- Follows redirects (including Google News links) to resolve real publisher URLs
- Extracts clean full-article Markdown with `trafilatura` (BeautifulSoup fallback)
- Extracts `og:image` / `twitter:image` lead cover thumbnail into `image_url`
- Deduplicates cross-newspaper coverage using fuzzy title matching (`difflib.SequenceMatcher`)
- Scores articles by banking relevance and flags top stories (`is_featured = true`)
- Generates crisp 2-bullet "Banker's Takeaway" summaries (EN or BN) for featured articles
  whenever `GEMINI_API_KEY` is configured

Usage:
    python scrape_news.py
    python scrape_news.py --dry-run
    python scrape_news.py --limit 30
"""

from __future__ import annotations

import argparse
import difflib
import html as html_lib
import json
import logging
import math
import re
from dataclasses import dataclass, field
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from urllib.parse import parse_qs, urljoin, urlparse

import httpx
from bs4 import BeautifulSoup

from config import (
    GEMINI_API_KEY,
    GEMINI_MODEL,
    get_http_client,
    get_supabase_client,
)

logger = logging.getLogger("scrape_news")

try:
    import feedparser
except ImportError:  # pragma: no cover
    feedparser = None  # type: ignore[assignment]

try:
    import trafilatura
except ImportError:  # pragma: no cover
    trafilatura = None  # type: ignore[assignment]

try:
    from google import genai
    from google.genai import types as genai_types
except ImportError:  # pragma: no cover
    genai = None  # type: ignore[assignment]
    genai_types = None  # type: ignore[assignment]


@dataclass(slots=True)
class NewsSource:
    name: str
    url: str
    kind: str  # 'rss' | 'html'
    filter_keywords: bool = True
    max_items: int = 8
    fallback_html_url: str | None = None


SOURCES: tuple[NewsSource, ...] = (
    NewsSource(
        name="The Business Standard",
        url="https://www.tbsnews.net/economy/banking/rss.xml",
        kind="rss",
        filter_keywords=False,
        max_items=15,
        fallback_html_url="https://www.tbsnews.net/economy/banking",
    ),
    NewsSource(
        name="TBS Economy",
        url="https://www.tbsnews.net/economy/rss.xml",
        kind="rss",
        filter_keywords=True,
        max_items=15,
        fallback_html_url="https://www.tbsnews.net/economy",
    ),
    NewsSource(
        name="The Daily Star Business",
        url="https://www.thedailystar.net/business/rss.xml",
        kind="rss",
        filter_keywords=True,
        max_items=15,
        fallback_html_url="https://www.thedailystar.net/business/economy",
    ),
    NewsSource(
        name="The Financial Express",
        url="https://thefinancialexpress.com.bd/economy",
        kind="html",
        filter_keywords=False,
        max_items=15,
    ),
    NewsSource(
        name="New Age Business",
        url="https://www.newagebd.net/articlelist/26/business",
        kind="html",
        filter_keywords=True,
        max_items=12,
    ),
    NewsSource(
        name="প্রথম আলো",
        url="https://www.prothomalo.com/feed/",
        kind="rss",
        filter_keywords=True,
        max_items=15,
        fallback_html_url="https://www.prothomalo.com/business",
    ),
    NewsSource(
        name="বণিক বার্তা",
        url="https://bonikbarta.com/bangladesh",
        kind="html",
        filter_keywords=True,
        max_items=12,
    ),
    NewsSource(
        name="সমকাল",
        url="https://samakal.com/economics",
        kind="html",
        filter_keywords=False,
        max_items=12,
    ),
    NewsSource(
        name="শেয়ার বিজ",
        url="https://sharebiz.net/feed/",
        kind="rss",
        filter_keywords=True,
        max_items=10,
        fallback_html_url="https://sharebiz.net/",
    ),
    NewsSource(
        name="বাংলানিউজ২৪ অর্থনীতি",
        url="https://www.banglanews24.com/category/%E0%A6%85%E0%A6%B0%E0%A7%8D%E0%A6%A5%E0%A6%A8%E0%A7%80%E0%A6%A4%E0%A6%BF/4",
        kind="html",
        filter_keywords=True,
        max_items=10,
    ),
    NewsSource(
        name="Google News BB & Policy (EN)",
        url="https://news.google.com/rss/search?q=(%22Bangladesh+Bank%22+OR+%22BRPD%22+OR+%22policy+rate%22+OR+%22treasury%22)+Bangladesh+when:7d&hl=en-BD&gl=BD&ceid=BD:en",
        kind="rss",
        filter_keywords=True,
        max_items=15,
    ),
    NewsSource(
        name="Google News Banks, NPL & Islamic (EN)",
        url="https://news.google.com/rss/search?q=(%22commercial+bank%22+OR+%22NPL%22+OR+%22liquidity%22+OR+%22Islamic+bank%22+OR+%22remittance%22)+Bangladesh+when:7d&hl=en-BD&gl=BD&ceid=BD:en",
        kind="rss",
        filter_keywords=True,
        max_items=15,
    ),
    NewsSource(
        name="Google News Forex, LC & CMSME (EN)",
        url="https://news.google.com/rss/search?q=(%22forex+reserve%22+OR+%22letter+of+credit%22+OR+%22CMSME%22+OR+%22SME+loan%22+OR+%22BanglaQR%22)+Bangladesh+when:7d&hl=en-BD&gl=BD&ceid=BD:en",
        kind="rss",
        filter_keywords=True,
        max_items=12,
    ),
    NewsSource(
        name="Google News BD Banking (বাংলা)",
        url="https://news.google.com/rss/search?q=(%22%E0%A6%AC%E0%A6%BE%E0%A6%82%E0%A6%B2%E0%A6%BE%E0%A6%A6%E0%A7%87%E0%A6%B6+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%96%E0%A7%87%E0%A6%B2%E0%A6%BE%E0%A6%AA%E0%A6%BF+%E0%A6%8B%E0%A6%A3%22+OR+%22%E0%A6%AE%E0%A7%81%E0%A6%A6%E0%A7%8D%E0%A6%B0%E0%A6%BE%E0%A6%A8%E0%A7%80%E0%A6%A4%E0%A6%BF%22+OR+%22%E0%A6%B0%E0%A6%BF%E0%A6%9C%E0%A6%BE%E0%A6%B0%E0%A7%8D%E0%A6%AD%22)+when:7d&hl=bn&gl=BD&ceid=BD:bn",
        kind="rss",
        filter_keywords=True,
        max_items=15,
    ),
    NewsSource(
        name="Google News Commercial & MFS (বাংলা)",
        url="https://news.google.com/rss/search?q=(%22%E0%A6%AC%E0%A6%BE%E0%A6%A3%E0%A6%BF%E0%A6%9C%E0%A7%8D%E0%A6%AF%E0%A6%BF%E0%A6%95+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%87%E0%A6%B8%E0%A6%B2%E0%A6%BE%E0%A6%AE%E0%A7%80+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%A4%E0%A6%BE%E0%A6%B0%E0%A6%B2%E0%A7%8D%E0%A6%AF%22+OR+%22%E0%A6%B0%E0%A7%87%E0%A6%AE%E0%A6%BF%E0%A6%9F%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%A8%E0%A7%8D%E0%A6%B8%22)+when:7d&hl=bn&gl=BD&ceid=BD:bn",
        kind="rss",
        filter_keywords=True,
        max_items=15,
    ),
    NewsSource(
        name="IMF / World Bank BD",
        url="https://www.imf.org/en/News/RSS?language=eng&country=BGD",
        kind="rss",
        filter_keywords=False,
        max_items=6,
    ),
)

# Weighted banking relevance signals (higher weight = stronger central-bank/desk signal).
RELEVANCE_WEIGHTS: dict[str, int] = {
    "bangladesh bank": 18,
    "বাংলাদেশ ব্যাংক": 18,
    "brpd": 16,
    "feid": 15,
    "dos ": 12,
    "npl": 15,
    "খেলাপি ঋণ": 16,
    "খেলাপি": 12,
    "repo": 14,
    "policy rate": 14,
    "মুদ্রানীতি": 16,
    "forex": 13,
    "reserve": 12,
    "রিজার্ভ": 14,
    "remittance": 12,
    "রেমিট্যান্স": 13,
    "lc ": 12,
    "এলসি": 12,
    "liquidity": 13,
    "তারল্য": 13,
    "inflation": 10,
    "মূল্যস্ফীতি": 11,
    "dollar": 9,
    "ডলার": 10,
    "interest rate": 10,
    "সুদহার": 10,
    "সুদের হার": 10,
    "t-bill": 10,
    "treasury": 9,
    "loan": 7,
    "ঋণ": 7,
    "bank": 5,
    "ব্যাংক": 5,
    "imf": 9,
    "world bank": 8,
    "আইএমএফ": 9,
    "mfs": 8,
    "bkash": 7,
    "nagad": 7,
    "অর্থনীতি": 4,
}

BANKING_KEYWORDS: tuple[str, ...] = tuple(RELEVANCE_WEIGHTS.keys())


@dataclass(slots=True)
class ScrapedArticle:
    title: str
    category: str
    source_name: str
    url: str
    published_at: datetime
    read_time_minutes: int
    content_markdown: str
    language: str = "en"
    image_url: str | None = None
    relevance_score: int = 0
    is_featured: bool = False
    key_takeaways: list[str] = field(default_factory=list)


def _normalize_key(text: str) -> str:
    cleaned = re.sub(r"[^\w\u0980-\u09FF]+", " ", text.strip().lower())
    return re.sub(r"\s+", " ", cleaned).strip()


def _detect_language(text: str) -> str:
    return "bn" if re.search(r"[\u0980-\u09FF]", text) else "en"


def _is_relevant(text: str) -> bool:
    lower = f" {text.lower()} "
    return any(kw in lower for kw in BANKING_KEYWORDS)


def _score_relevance(title: str, body: str) -> int:
    title_low = f" {title.lower()} "
    body_low = f" {body[:1500].lower()} "
    score = 0
    for kw, weight in RELEVANCE_WEIGHTS.items():
        if kw in title_low:
            score += weight * 2
        elif kw in body_low:
            score += weight
    return score


def _is_fuzzy_duplicate(candidate_norm: str, existing_norms: list[str]) -> bool:
    if not candidate_norm:
        return True
    for existing in existing_norms:
        if candidate_norm == existing:
            return True
        if difflib.SequenceMatcher(None, candidate_norm, existing).ratio() >= 0.72:
            return True
    return False


def _strip_html(raw: str) -> str:
    if not raw:
        return ""
    decoded = html_lib.unescape(html_lib.unescape(raw))
    soup = BeautifulSoup(decoded, "lxml")
    for tag in soup(["script", "style", "noscript"]):
        tag.decompose()
    text = " ".join(soup.get_text(" ", strip=True).split())
    text = html_lib.unescape(text)
    return re.sub(r"<[^>]+>", " ", text).strip()


def _infer_category(text: str) -> str:
    lower = text.lower()
    if any(
        k in lower
        for k in (
            "remittance",
            "forex",
            "reserve",
            "dollar",
            "lc ",
            "feid",
            "রিজার্ভ",
            "রেমিট্যান্স",
            "ডলার",
            "এলসি",
        )
    ):
        return "Forex & LC"
    if any(
        k in lower
        for k in (
            "bangladesh bank",
            "brpd",
            "dos ",
            "monetary",
            "repo",
            "বাংলাদেশ ব্যাংক",
            "মুদ্রানীতি",
        )
    ):
        return "Central Bank"
    if any(
        k in lower
        for k in (
            "imf",
            "world bank",
            "adb",
            "fed ",
            "global",
            "আইএমএফ",
            "বিশ্বব্যাংক",
        )
    ):
        return "Global"
    if any(
        k in lower
        for k in (
            "inflation",
            "gdp",
            "budget",
            "t-bill",
            "treasury",
            "মূল্যস্ফীতি",
            "বাজেট",
        )
    ):
        return "Macro"
    if any(
        k in lower
        for k in (
            "npl",
            "loan",
            "liquidity",
            "sme",
            "খেলাপি",
            "ঋণ",
            "তারল্য",
            "ব্যাংক",
        )
    ):
        return "Banks & NPL"
    return "Central Bank"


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
    return max(2, min(10, math.ceil(words / 180)))


def _resolve_real_url(client: httpx.Client, raw_url: str) -> tuple[str, str | None]:
    """Follow redirects (and extract embedded redirect links if needed) to find
    the real publisher URL and optional pre-fetched HTML."""
    parsed = urlparse(raw_url)
    qs_url = parse_qs(parsed.query).get("url", [])
    target = qs_url[0] if qs_url and qs_url[0].startswith("http") else raw_url

    try:
        resp = client.get(target, timeout=18.0, follow_redirects=True)
        final_url = str(resp.url)
        html_text = resp.text if resp.status_code == 200 else None

        # Handle meta-refresh or Google News JS/anchor interstitial redirects
        if (
            html_text
            and "news.google.com" in urlparse(final_url).netloc
        ):
            soup = BeautifulSoup(html_text, "lxml")
            meta = soup.find("meta", attrs={"http-equiv": re.compile("refresh", re.I)})
            if meta and meta.get("content"):
                m = re.search(r"url=(https?://\S+)", str(meta["content"]), re.I)
                if m:
                    return _follow_direct(client, m.group(1).strip("'\""))
            canonical = soup.find("link", rel="canonical")
            if canonical and canonical.get("href"):
                cand = str(canonical["href"]).strip()
                if cand.startswith("http") and "news.google.com" not in cand:
                    return _follow_direct(client, cand)
        return final_url, html_text
    except Exception:
        return target, None


def _follow_direct(client: httpx.Client, url: str) -> tuple[str, str | None]:
    try:
        resp = client.get(url, timeout=16.0, follow_redirects=True)
        return str(resp.url), (resp.text if resp.status_code == 200 else None)
    except Exception:
        return url, None


def _is_placeholder_logo_url(url: str | None) -> bool:
    if not url:
        return True
    lower = url.strip().lower()
    if not lower.startswith("http"):
        return True
    return any(
        bad in lower
        for bad in (
            "lh3.googleusercontent.com",
            "news.google.com",
            "gstatic.com",
            "/favicon",
        )
    ) or lower.endswith(".svg")


def _extract_cover_image(soup: BeautifulSoup, base_url: str) -> str | None:
    for prop in (
        ("property", "og:image"),
        ("name", "twitter:image"),
        ("property", "og:image:secure_url"),
    ):
        tag = soup.find("meta", attrs={prop[0]: prop[1]})
        if tag and tag.get("content"):
            cand = urljoin(base_url, str(tag["content"]).strip())
            if cand.startswith("http") and not _is_placeholder_logo_url(cand):
                return cand
    return None


def _extract_article_details(
    client: httpx.Client,
    raw_url: str,
) -> tuple[str, str, str | None]:
    """Return `(resolved_url, content_markdown, image_url)` using trafilatura + bs4 fallback."""
    resolved_url, html_text = _resolve_real_url(client, raw_url)
    if not html_text:
        return resolved_url, "", None

    soup = BeautifulSoup(html_text, "lxml")
    image_url = _extract_cover_image(soup, resolved_url)

    extracted_md = ""
    if trafilatura is not None:
        try:
            md = trafilatura.extract(
                html_text,
                url=resolved_url,
                output_format="markdown",
                include_comments=False,
                include_tables=False,
                favor_precision=True,
            )
            if md:
                extracted_md = md.strip()
        except Exception as exc:
            logger.debug("trafilatura fallback triggered for %s: %s", resolved_url, exc)

    if len(extracted_md) < 140:
        for tag in soup(["script", "style", "nav", "header", "footer", "aside", "form"]):
            tag.decompose()
        paragraphs: list[str] = []
        root = soup.find("article") or soup.find("main") or soup
        for p in root.find_all("p"):
            txt = " ".join(p.get_text(" ", strip=True).split())
            if len(txt) >= 45:
                paragraphs.append(txt)
            if len(paragraphs) >= 10:
                break
        bs_md = "\n\n".join(paragraphs)
        if len(bs_md) > len(extracted_md):
            extracted_md = bs_md

    if len(extracted_md) < 80:
        for meta_attrs in (
            {"property": "og:description"},
            {"name": "description"},
            {"name": "twitter:description"},
        ):
            m_tag = soup.find("meta", attrs=meta_attrs)
            if m_tag and m_tag.get("content"):
                desc_txt = _strip_html(str(m_tag["content"]))
                if len(desc_txt) > len(extracted_md):
                    extracted_md = desc_txt
                    break

    return resolved_url, extracted_md, image_url


def _generate_banker_takeaways(article: ScrapedArticle) -> list[str]:
    """Generate a crisp 2-bullet Banker's Takeaway via Gemini for featured articles."""
    if not GEMINI_API_KEY or genai is None or genai_types is None:
        return []
    try:
        lang_hint = "Bangla (বাংলা)" if article.language == "bn" else "English"
        client = genai.Client(api_key=GEMINI_API_KEY)
        prompt = (
            f"Write exactly 2 concise bullet takeaways in {lang_hint} for a Bangladeshi "
            "commercial bank treasury/credit officer from this article. Keep each bullet "
            "under 140 characters. Return ONLY a JSON array of 2 strings.\n\n"
            f"Title: {article.title}\n"
            f"Article:\n{article.content_markdown[:3000]}"
        )
        resp = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config=genai_types.GenerateContentConfig(
                temperature=0.25,
                response_mime_type="application/json",
            ),
        )
        raw = (resp.text or "").strip()
        raw = re.sub(r"^```(?:json)?\s*|\s*```$", "", raw)
        items = json.loads(raw)
        if isinstance(items, list):
            return [
                str(x).strip()
                for x in items
                if str(x).strip()
            ][:2]
    except Exception as exc:
        logger.debug("Takeaway generation skipped for %s: %s", article.title[:40], exc)
    return []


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

            entry_source = ""
            if isinstance(entry.get("source"), dict):
                entry_source = str(entry["source"].get("title", "")).strip()
            if entry_source and title.endswith(f" - {entry_source}"):
                title = title[: -len(entry_source) - 3].strip()

            if source.filter_keywords and not _is_relevant(f"{title} {summary}"):
                continue

            pub_raw = entry.get("published") or entry.get("updated")
            published_at = _parse_datetime(str(pub_raw) if pub_raw else None)

            resolved_url, extracted_md, image_url = _extract_article_details(client, link)
            clean_summary = (
                ""
                if (
                    not summary
                    or summary.lower() == title.lower()
                    or summary.lower().startswith(title.lower())
                    or "http://" in summary
                    or "https://" in summary
                )
                else summary
            )
            body = extracted_md if len(extracted_md) >= 80 else clean_summary
            if not body:
                resolved_src = entry_source or source.name
                inferred_cat = _infer_category(title)
                body = f"{title} — {inferred_cat} report by {resolved_src}."

            if not _is_relevant(f"{title} {body[:400]}"):
                continue

            lang = _detect_language(f"{title} {body[:200]}")
            score = _score_relevance(title, body)
            resolved_source = entry_source or source.name

            articles.append(
                ScrapedArticle(
                    title=title[:220],
                    category=_infer_category(f"{title} {body[:300]}"),
                    source_name=resolved_source,
                    url=resolved_url,
                    published_at=published_at,
                    read_time_minutes=_estimate_read_time(body),
                    content_markdown=body,
                    language=lang,
                    image_url=image_url,
                    relevance_score=score,
                )
            )
            if len(articles) >= source.max_items:
                break
        return articles
    except Exception as exc:
        logger.warning("RSS fetch skipped for %s (%s): %s", source.name, source.url, exc)
        if source.fallback_html_url:
            fallback = NewsSource(
                name=source.name,
                url=source.fallback_html_url,
                kind="html",
                filter_keywords=source.filter_keywords,
                max_items=source.max_items,
            )
            return fetch_html_source(client, fallback)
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
            if len(title) < 28 or len(title) > 220:
                continue
            if source.filter_keywords and not _is_relevant(title):
                continue

            seen_hrefs.add(href)
            resolved_url, extracted_md, image_url = _extract_article_details(client, href)
            body = extracted_md or title
            lang = _detect_language(f"{title} {body[:200]}")

            articles.append(
                ScrapedArticle(
                    title=title,
                    category=_infer_category(f"{title} {body[:300]}"),
                    source_name=source.name,
                    url=resolved_url,
                    published_at=datetime.now(timezone.utc),
                    read_time_minutes=_estimate_read_time(body),
                    content_markdown=body,
                    language=lang,
                    image_url=image_url,
                    relevance_score=_score_relevance(title, body),
                )
            )
            if len(articles) >= source.max_items:
                break
        return articles
    except Exception as exc:
        logger.warning("HTML fetch skipped for %s (%s): %s", source.name, source.url, exc)
        return []


def _load_existing_news_index(supabase) -> tuple[list[str], set[str]]:
    """Paginate through all archived news rows so duplicates are never re-inserted
    and older archive articles are preserved indefinitely."""
    existing_norms: list[str] = []
    existing_urls: set[str] = set()
    page_size = 500
    offset = 0
    while True:
        rows = (
            supabase.table("news_articles")
            .select("title,source_url")
            .range(offset, offset + page_size - 1)
            .execute()
            .data
            or []
        )
        for r in rows:
            if r.get("title"):
                existing_norms.append(_normalize_key(str(r["title"])))
            if r.get("source_url"):
                existing_urls.add(str(r["source_url"]).strip())
        if len(rows) < page_size:
            break
        offset += page_size
    return existing_norms, existing_urls


def sync_news(*, limit: int = 80, dry_run: bool = False) -> int:
    supabase = None if dry_run else get_supabase_client()
    existing_norms: list[str] = []
    existing_urls: set[str] = set()
    if supabase is not None:
        existing_norms, existing_urls = _load_existing_news_index(supabase)
    logger.info(
        "Loaded %d existing news titles (%d URLs) from Supabase archive.",
        len(existing_norms),
        len(existing_urls),
    )

    candidates: list[ScrapedArticle] = []
    seen_norms = list(existing_norms)
    seen_urls: set[str] = set(existing_urls)

    with get_http_client() as client:
        for source in SOURCES:
            items = (
                fetch_rss_source(client, source)
                if source.kind == "rss"
                else fetch_html_source(client, source)
            )
            logger.info("Source %s returned %d candidates.", source.name, len(items))
            for item in items:
                norm = _normalize_key(item.title)
                if item.url in seen_urls or _is_fuzzy_duplicate(norm, seen_norms):
                    continue
                seen_norms.append(norm)
                seen_urls.add(item.url)
                candidates.append(item)

    # Sort by relevance + recency, cap to limit, and mark top stories featured.
    candidates.sort(
        key=lambda a: (a.relevance_score, a.published_at.timestamp()),
        reverse=True,
    )
    collected = candidates[:limit]
    for idx, item in enumerate(collected):
        if idx < 4 or item.relevance_score >= 35:
            item.is_featured = True
            item.key_takeaways = _generate_banker_takeaways(item)

    inserted = 0
    for article in collected:
        if dry_run:
            logger.info(
                "[DRY-RUN] [%s][%s][score=%d%s] %s (%d words, img=%s)",
                article.source_name,
                article.language,
                article.relevance_score,
                " FEATURED" if article.is_featured else "",
                article.title,
                len(article.content_markdown.split()),
                bool(article.image_url),
            )
            inserted += 1
            continue

        assert supabase is not None
        safe_image = None if _is_placeholder_logo_url(article.image_url) else article.image_url
        rich_payload = {
            "title": article.title,
            "category": article.category,
            "source_name": article.source_name,
            "published_at": article.published_at.isoformat(),
            "read_time_minutes": article.read_time_minutes,
            "language": article.language,
            "source_url": article.url,
            "image_url": safe_image,
            "is_featured": article.is_featured,
            "key_takeaways": article.key_takeaways,
            "content_markdown": article.content_markdown,
        }
        try:
            supabase.table("news_articles").upsert(
                rich_payload,
                on_conflict="source_url",
            ).execute()
            inserted += 1
            logger.info("Saved [%s] %s", article.source_name, article.title[:70])
        except Exception as exc:
            # Backwards-compatible fallback if remote table hasn't added new columns yet.
            logger.debug("Retrying minimal news payload (%s)", exc)
            try:
                minimal_md = (
                    f"{article.content_markdown}\n\n"
                    f"Source: {article.source_name}\nOriginal link: {article.url}"
                )
                supabase.table("news_articles").upsert(
                    {
                        "title": article.title,
                        "category": article.category,
                        "source_name": article.source_name,
                        "published_at": article.published_at.isoformat(),
                        "read_time_minutes": article.read_time_minutes,
                        "source_url": article.url,
                        "content_markdown": minimal_md,
                    },
                    on_conflict="source_url",
                ).execute()
                inserted += 1
            except Exception as exc2:
                logger.error("Failed upserting news '%s': %s", article.title[:50], exc2)

    logger.info("News archive sync finished. Upserted articles: %d", inserted)
    return inserted


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scrape live Bangla & English banking news archive into Supabase."
    )
    parser.add_argument(
        "--limit",
        type=int,
        default=80,
        help="Maximum fresh articles to upsert per run (default: 80).",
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
