import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/news/data/mock_news_data.dart';
import '../../features/news/models/news_article_model.dart';
import '../services/supabase_config.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/ios_pagination_widgets.dart';

class _RssFeedSpec {
  const _RssFeedSpec({
    required this.sourceName,
    required this.url,
  });

  final String sourceName;
  final String url;
}

/// Fetches banking news briefings from Supabase `news_articles`, parses live
/// Bangla & English banking RSS feeds on demand with strict HTML sanitization
/// and banking relevance filtering, and caches the latest 30 articles locally.
class NewsRepository {
  NewsRepository({SupabaseClient? client, http.Client? httpClient})
      : _overrideClient = client,
        _httpClient = httpClient ?? http.Client();

  final SupabaseClient? _overrideClient;
  final http.Client _httpClient;

  static const String _offlineCacheKey = 'cached_news_articles_v2';
  static const int _maxCachedArticles = 30;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  static const List<_RssFeedSpec> _rssFeeds = [
    _RssFeedSpec(
      sourceName: 'The Business Standard',
      url: 'https://www.tbsnews.net/economy/banking/rss.xml',
    ),
    _RssFeedSpec(
      sourceName: 'The Business Standard',
      url: 'https://www.tbsnews.net/economy/rss.xml',
    ),
    _RssFeedSpec(
      sourceName: 'The Daily Star Business',
      url: 'https://www.thedailystar.net/business/rss.xml',
    ),
    _RssFeedSpec(
      sourceName: 'The Financial Express',
      url: 'https://thefinancialexpress.com.bd/feed',
    ),
    _RssFeedSpec(
      sourceName: 'New Age Business',
      url: 'https://www.newagebd.net/rss',
    ),
    _RssFeedSpec(
      sourceName: 'প্রথম আলো',
      url: 'https://www.prothomalo.com/feed/',
    ),
    _RssFeedSpec(
      sourceName: 'বণিক বার্তা',
      url: 'https://bonikbarta.com/rss.xml',
    ),
    _RssFeedSpec(
      sourceName: 'সমকাল',
      url: 'https://samakal.com/feed',
    ),
    _RssFeedSpec(
      sourceName: 'শেয়ার বিজ',
      url: 'https://sharebiz.net/feed/',
    ),
    _RssFeedSpec(
      sourceName: 'BB Policy & Treasury',
      url:
          'https://news.google.com/rss/search?q=(%22Bangladesh+Bank%22+OR+%22policy+rate%22+OR+%22repo%22+OR+%22T-bill%22)+Bangladesh+when:7d&hl=en-BD&gl=BD&ceid=BD:en',
    ),
    _RssFeedSpec(
      sourceName: 'Banks, NPL & Liquidity',
      url:
          'https://news.google.com/rss/search?q=(%22commercial+bank%22+OR+%22NPL%22+OR+%22excess+liquidity%22+OR+%22Islamic+bank%22)+Bangladesh+when:7d&hl=en-BD&gl=BD&ceid=BD:en',
    ),
    _RssFeedSpec(
      sourceName: 'বাংলাদেশ ব্যাংক ও মুদ্রানীতি',
      url:
          'https://news.google.com/rss/search?q=(%22%E0%A6%AC%E0%A6%BE%E0%A6%82%E0%A6%B2%E0%A6%BE%E0%A6%A6%E0%A7%87%E0%A6%B6+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%96%E0%A7%87%E0%A6%B2%E0%A6%BE%E0%A6%AA%E0%A6%BF+%E0%A6%8B%E0%A6%A3%22+OR+%22%E0%A6%AE%E0%A7%81%E0%A6%A6%E0%A7%8D%E0%A6%B0%E0%A6%BE%E0%A6%A8%E0%A7%80%E0%A6%A4%E0%A6%BF%22)+when:7d&hl=bn&gl=BD&ceid=BD:bn',
    ),
    _RssFeedSpec(
      sourceName: 'বাণিজ্যিক ব্যাংক ও বৈদেশিক মুদ্রা',
      url:
          'https://news.google.com/rss/search?q=(%22%E0%A6%AC%E0%A6%BE%E0%A6%A3%E0%A6%BF%E0%A6%9C%E0%A7%8D%E0%A6%AF%E0%A6%BF%E0%A6%95+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%87%E0%A6%B8%E0%A6%B2%E0%A6%BE%E0%A6%AE%E0%A7%80+%E0%A6%AC%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%82%E0%A6%95%22+OR+%22%E0%A6%B0%E0%A6%BF%E0%A6%9C%E0%A6%BE%E0%A6%B0%E0%A7%8D%E0%A6%AD%22+OR+%22%E0%A6%B0%E0%A7%87%E0%A6%AE%E0%A6%BF%E0%A6%9F%E0%A7%8D%E0%A6%AF%E0%A6%BE%E0%A6%A8%E0%A7%8D%E0%A6%B8%22)+when:7d&hl=bn&gl=BD&ceid=BD:bn',
    ),
  ];

  /// Strict banking/finance/macro terms — general political or unrelated articles
  /// without these signals are dropped.
  static const List<String> _strictBankingKeywords = [
    'bangladesh bank',
    'central bank',
    'brpd',
    'feid',
    'bfiu',
    'commercial bank',
    'islamic bank',
    'banking sector',
    'scheduled bank',
    'repo',
    'policy rate',
    'call money',
    't-bill',
    'treasury',
    'inflation',
    'forex',
    'foreign exchange',
    'reserve',
    'bpm6',
    'remittance',
    'npl',
    'non-performing',
    'loan classification',
    'provisioning',
    'liquidity',
    'credit growth',
    'interest rate',
    'deposit',
    'lc ',
    'letter of credit',
    'mfs',
    'banglaqr',
    'bkash',
    'nagad',
    'imf',
    'world bank',
    'bank',
    'ব্যাংক',
    'বাংলাদেশ ব্যাংক',
    'কেন্দ্রীয় ব্যাংক',
    'বাণিজ্যিক ব্যাংক',
    'ইসলামী ব্যাংক',
    'মুদ্রানীতি',
    'মূল্যস্ফীতি',
    'রেমিট্যান্স',
    'প্রবাসী আয়',
    'রিজার্ভ',
    'ডলার',
    'ঋণ',
    'খেলাপি',
    'আমানত',
    'তারল্য',
    'সুদহার',
    'সুদের হার',
    'এলসি',
    'ট্রেজারি',
    'বন্ড',
    'বিকাশ',
    'নগদ',
    'আইএমএফ',
    'অর্থনীতি',
  ];

  /// Decodes HTML entities (including double-escaped tags like `&lt;a href=...&gt;`)
  /// BEFORE stripping all HTML tags so raw markup never leaks into UI text.
  static String sanitizeHtmlToPlainText(String raw) {
    if (raw.isEmpty) return '';
    var s = raw.trim();
    if (s.startsWith('<![CDATA[') && s.endsWith(']]>')) {
      s = s.substring(9, s.length - 3);
    }

    String decodeEntities(String input) {
      var out = input
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'")
          .replaceAll('&#x27;', "'")
          .replaceAll('&apos;', "'")
          .replaceAll('&nbsp;', ' ')
          .replaceAll('&mdash;', '—')
          .replaceAll('&ndash;', '–')
          .replaceAll('&rsquo;', '’')
          .replaceAll('&lsquo;', '‘')
          .replaceAll('&rdquo;', '”')
          .replaceAll('&ldquo;', '“');

      out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
        final code = int.tryParse(m.group(1) ?? '');
        return (code != null && code > 0 && code <= 0x10FFFF)
            ? String.fromCharCode(code)
            : ' ';
      });
      out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
        final code = int.tryParse(m.group(1) ?? '', radix: 16);
        return (code != null && code > 0 && code <= 0x10FFFF)
            ? String.fromCharCode(code)
            : ' ';
      });
      return out;
    }

    // Two decode passes handle double-encoded XML entities before tag stripping.
    s = decodeEntities(decodeEntities(s));
    s = s
        .replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');

    // Run a final decode pass in case decoded entities remained inside text.
    s = decodeEntities(s);
    return s
        .replaceAll(RegExp(r'[ \t\r\f\v]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<List<NewsArticleModel>> readCachedArticles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_offlineCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(NewsArticleModel.fromJson)
          .where(
            (a) =>
                a.headline.isNotEmpty &&
                isStrictlyBankingRelevant('${a.headline} ${a.excerpt}'),
          )
          .map(_sanitizeArticle)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeCachedArticles(List<NewsArticleModel> articles) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final toStore = articles
          .take(_maxCachedArticles)
          .map((a) => a.toJson())
          .toList(growable: false);
      await prefs.setString(_offlineCacheKey, jsonEncode(toStore));
    } catch (_) {
      // Cache persistence is best-effort.
    }
  }

  NewsArticleModel _sanitizeArticle(NewsArticleModel a) {
    final cleanHeadline = sanitizeHtmlToPlainText(a.headline);
    final cleanExcerpt = sanitizeHtmlToPlainText(a.excerpt);
    final cleanTakeaways = a.keyTakeaways
        .map(sanitizeHtmlToPlainText)
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final cleanParagraphs = a.bodyParagraphs
        .map(sanitizeHtmlToPlainText)
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    final cleanMd = a.contentMarkdown != null
        ? sanitizeHtmlToPlainText(a.contentMarkdown!)
        : null;
    final cleanImage = sanitizeImageUrl(a.imageUrl);

    return NewsArticleModel(
      id: a.id,
      category: a.category,
      headline: cleanHeadline,
      excerpt: cleanExcerpt,
      source: sanitizeHtmlToPlainText(a.source),
      author: a.author,
      publishedAt: a.publishedAt,
      publishTimeLabel: a.publishTimeLabel,
      readTimeMinutes: a.readTimeMinutes,
      bodyParagraphs: cleanParagraphs,
      keyTakeaways: cleanTakeaways,
      relatedCircularId: a.relatedCircularId,
      keywords: a.keywords,
      contentMarkdown: cleanMd,
      sourceUrl: a.sourceUrl,
      imageUrl: cleanImage,
      language: a.language,
      rawCategoryLabel: a.rawCategoryLabel,
      isFeatured: a.isFeatured,
    );
  }

  /// Ignores generic Google News placeholder `G` icons and broken URLs.
  static bool isPlaceholderImageUrl(String? url) {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty || !trimmed.startsWith('http')) {
      return true;
    }
    final lower = trimmed.toLowerCase();
    return lower.contains('lh3.googleusercontent.com') ||
        lower.contains('news.google.com') ||
        lower.contains('gstatic.com') ||
        lower.endsWith('.svg') ||
        lower.contains('/favicon');
  }

  static String? sanitizeImageUrl(String? url) =>
      isPlaceholderImageUrl(url) ? null : url!.trim();

  /// Fetches a paginated slice of news articles directly via Supabase `.range(from, to)`
  /// with `CountOption.exact`, falling back to offline cached / mock slices.
  Future<PaginatedResult<NewsArticleModel>> fetchArticlesPage({
    int page = 1,
    int pageSize = 50,
    NewsLanguageFilter language = NewsLanguageFilter.all,
    NewsFilterChip categoryChip = NewsFilterChip.all,
    String searchQuery = '',
  }) async {
    final safePage = page < 1 ? 1 : page;
    final from = (safePage - 1) * pageSize;
    final to = from + pageSize - 1;
    final client = _client;

    if (client == null) {
      return _localPaginatedNews(
        page: safePage,
        pageSize: pageSize,
        language: language,
        categoryChip: categoryChip,
        searchQuery: searchQuery,
      );
    }

    try {
      var query = client.from('news_articles').select();
      if (language == NewsLanguageFilter.bangla) {
        query = query.eq('language', 'bn');
      } else if (language == NewsLanguageFilter.english) {
        query = query.eq('language', 'en');
      }

      final categoriesForChip = switch (categoryChip) {
        NewsFilterChip.all => null,
        NewsFilterChip.centralBank => const ['Central Bank', 'Monetary Policy'],
        NewsFilterChip.forexLc => const ['Forex & LC', 'Forex'],
        NewsFilterChip.banksNpl => const [
            'Banks & NPL',
            'Banking Regulation',
            'Digital Payments',
            'SME & Credit',
          ],
        NewsFilterChip.macro => const ['Macro', 'Monetary Policy'],
        NewsFilterChip.global => const ['Global'],
      };
      if (categoriesForChip != null) {
        query = query.inFilter('category', categoriesForChip);
      }

      final q = searchQuery.trim();
      if (q.isNotEmpty) {
        final tokens = SearchQueryHelper.tokenize(q);
        for (final token in tokens) {
          final safeTok = token.replaceAll(',', ' ').replaceAll("'", '');
          if (safeTok.isEmpty) continue;
          query = query.or(
            'title.ilike.%$safeTok%,content_markdown.ilike.%$safeTok%,source_name.ilike.%$safeTok%',
          );
        }
      }

      final res = await query
          .order('published_at', ascending: false)
          .range(from, to)
          .count(CountOption.exact);

      final mapped = res.data
          .map((r) => _mapArticleRow(Map<String, dynamic>.from(r)))
          .map(_sanitizeArticle)
          .toList(growable: false);

      if (mapped.isEmpty &&
          safePage == 1 &&
          q.isEmpty &&
          language == NewsLanguageFilter.all &&
          categoryChip == NewsFilterChip.all) {
        return await _localPaginatedNews(
          page: safePage,
          pageSize: pageSize,
          language: language,
          categoryChip: categoryChip,
          searchQuery: searchQuery,
        );
      }

      if (safePage == 1 &&
          mapped.isNotEmpty &&
          language == NewsLanguageFilter.all &&
          categoryChip == NewsFilterChip.all &&
          q.isEmpty) {
        await _writeCachedArticles(mapped);
      }

      return PaginatedResult<NewsArticleModel>(
        items: mapped,
        totalCount: res.count > 0 ? res.count : mapped.length,
        page: safePage,
        pageSize: pageSize,
      );
    } catch (_) {
      return _localPaginatedNews(
        page: safePage,
        pageSize: pageSize,
        language: language,
        categoryChip: categoryChip,
        searchQuery: searchQuery,
      );
    }
  }

  Future<PaginatedResult<NewsArticleModel>> _localPaginatedNews({
    required int page,
    required int pageSize,
    required NewsLanguageFilter language,
    required NewsFilterChip categoryChip,
    required String searchQuery,
  }) async {
    final cached = await readCachedArticles();
    final source = cached.isNotEmpty ? cached : MockNewsData.articles;
    final filtered = source
        .where(
          (a) =>
              a.matchesLanguage(language) &&
              a.matchesFilterChip(categoryChip) &&
              a.matchesQuery(searchQuery),
        )
        .toList(growable: false)
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    final total = filtered.length;
    final from = ((page - 1) * pageSize).clamp(0, total);
    final to = (from + pageSize).clamp(0, total);

    return PaginatedResult<NewsArticleModel>(
      items: filtered.sublist(from, to),
      totalCount: total,
      page: page,
      pageSize: pageSize,
    );
  }

  /// Live server-side Supabase search across all archived `news_articles`
  /// (`title`, `content_markdown`, `source_name`) ordered by `published_at`.
  Future<PaginatedResult<NewsArticleModel>> searchArticles({
    String query = '',
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 100,
  }) async {
    final client = _client;
    final tokens = SearchQueryHelper.tokenize(query);

    if (client == null) {
      return _localSearchArticles(
        tokens: tokens,
        fromDate: fromDate,
        toDate: toDate,
        limit: limit,
      );
    }

    try {
      var q = client.from('news_articles').select();
      for (final token in tokens) {
        final safeTok = token.replaceAll(',', ' ').replaceAll("'", '');
        if (safeTok.isEmpty) continue;
        q = q.or(
          'title.ilike.%$safeTok%,content_markdown.ilike.%$safeTok%,source_name.ilike.%$safeTok%',
        );
      }

      if (fromDate != null) {
        final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
        q = q.gte('published_at', start.toUtc().toIso8601String());
      }
      if (toDate != null) {
        final end = DateTime(
          toDate.year,
          toDate.month,
          toDate.day,
          23,
          59,
          59,
        );
        q = q.lte('published_at', end.toUtc().toIso8601String());
      }

      final res = await q
          .order('published_at', ascending: false)
          .range(0, limit - 1)
          .count(CountOption.exact);

      final mapped = res.data
          .map((r) => _mapArticleRow(Map<String, dynamic>.from(r)))
          .map(_sanitizeArticle)
          .toList(growable: false);

      return PaginatedResult<NewsArticleModel>(
        items: mapped,
        totalCount: res.count > 0 ? res.count : mapped.length,
        page: 1,
        pageSize: limit,
      );
    } catch (_) {
      return _localSearchArticles(
        tokens: tokens,
        fromDate: fromDate,
        toDate: toDate,
        limit: limit,
      );
    }
  }

  Future<PaginatedResult<NewsArticleModel>> _localSearchArticles({
    required List<String> tokens,
    DateTime? fromDate,
    DateTime? toDate,
    required int limit,
  }) async {
    final cached = await readCachedArticles();
    final source = cached.isNotEmpty ? cached : MockNewsData.articles;
    final filtered = source.where((a) {
      if (fromDate != null) {
        final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
        if (a.publishedAt.isBefore(start)) return false;
      }
      if (toDate != null) {
        final end = DateTime(
          toDate.year,
          toDate.month,
          toDate.day,
          23,
          59,
          59,
        );
        if (a.publishedAt.isAfter(end)) return false;
      }
      if (tokens.isNotEmpty) {
        final hay =
            '${a.headline} ${a.excerpt} ${a.contentMarkdown ?? ''} ${a.source} ${a.category.label}'
                .toLowerCase();
        if (!tokens.every((t) => hay.contains(t.toLowerCase()))) return false;
      }
      return true;
    }).toList(growable: false)
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    return PaginatedResult<NewsArticleModel>(
      items: filtered.take(limit).toList(growable: false),
      totalCount: filtered.length,
      page: 1,
      pageSize: limit,
    );
  }

  Future<List<NewsArticleModel>> fetchArticles({
    bool includeRssFallback = false,
  }) async {
    final baseArticles = <NewsArticleModel>[];
    final client = _client;

    if (client != null) {
      try {
        final rows = await client
            .from('news_articles')
            .select()
            .order('published_at', ascending: false)
            .limit(_maxCachedArticles);
        if (rows.isNotEmpty) {
          baseArticles.addAll(
            rows
                .map((r) => _mapArticleRow(Map<String, dynamic>.from(r)))
                .where(
                  (a) => isStrictlyBankingRelevant('${a.headline} ${a.excerpt}'),
                ),
          );
        }
      } catch (_) {
        // Offline or missing key; handled below.
      }
    }

    if (includeRssFallback) {
      final rssArticles = await _fetchLiveRssFeeds();
      if (rssArticles.isNotEmpty) {
        baseArticles.addAll(rssArticles);
      }
    }

    if (baseArticles.isEmpty) {
      final cached = await readCachedArticles();
      if (cached.isNotEmpty) return cached;
      return MockNewsData.articles;
    }

    final seen = <String>{};
    final merged = <NewsArticleModel>[];
    for (final item in [...baseArticles, ...MockNewsData.articles]) {
      final clean = _sanitizeArticle(item);
      final key = clean.headline.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      merged.add(clean);
    }
    merged.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final capped = merged.take(_maxCachedArticles).toList(growable: false);
    await _writeCachedArticles(capped);
    return capped;
  }

  /// Public helper fetching all configured direct & Google News RSS feeds concurrently.
  Future<List<NewsArticleModel>> fetchLiveRssArticles() => _fetchLiveRssFeeds();

  Future<List<NewsArticleModel>> _fetchLiveRssFeeds() async {
    final batches = await Future.wait(
      _rssFeeds.map((spec) async {
        try {
          final resp = await _httpClient.get(
            Uri.parse(spec.url),
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/128.0.0.0 Mobile Safari/537.36',
              'Accept': 'application/rss+xml, application/xml, text/xml',
            },
          ).timeout(const Duration(seconds: 7));

          if (resp.statusCode != 200 || resp.body.isEmpty) {
            return const <NewsArticleModel>[];
          }
          return parseRssFeedXml(
            resp.body,
            sourceName: spec.sourceName,
            filterKeywords: true,
          );
        } catch (_) {
          return const <NewsArticleModel>[];
        }
      }),
    );
    return batches.expand((list) => list).toList(growable: false);
  }

  /// Pure-Dart RSS XML parser extracting clean Bangla & English banking items
  /// with double-decoded HTML tag removal and strict banking relevance filtering.
  List<NewsArticleModel> parseRssFeedXml(
    String xml, {
    required String sourceName,
    bool filterKeywords = true,
  }) {
    final itemMatches = RegExp(
      r'<item\b[^>]*>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xml);

    final parsed = <NewsArticleModel>[];
    for (final m in itemMatches) {
      final block = m.group(1) ?? '';
      var title = sanitizeHtmlToPlainText(_extractTag(block, 'title'));
      final link = sanitizeHtmlToPlainText(_extractTag(block, 'link'));
      final contentEncoded =
          sanitizeHtmlToPlainText(_extractTag(block, 'content:encoded'));
      final rawDesc = sanitizeHtmlToPlainText(_extractTag(block, 'description'));
      final leadSource =
          contentEncoded.length > rawDesc.length ? contentEncoded : rawDesc;
      final sourceTag = sanitizeHtmlToPlainText(_extractTag(block, 'source'));
      final pubRaw = sanitizeHtmlToPlainText(_extractTag(block, 'pubDate'));
      final imageUrl = _extractImageAttr(block);

      if (title.isEmpty || link.isEmpty) continue;

      final resolvedSource = sourceTag.isNotEmpty ? sourceTag : sourceName;
      if (sourceTag.isNotEmpty && title.endsWith(' - $sourceTag')) {
        title = title.substring(0, title.length - sourceTag.length - 3).trim();
      }

      if (filterKeywords && !isStrictlyBankingRelevant('$title $leadSource')) {
        continue;
      }

      // Google News descriptions often repeat headline + source after stripping <a>/<font>.
      final descIsRedundant = leadSource.isEmpty ||
          leadSource.toLowerCase() == title.toLowerCase() ||
          leadSource.toLowerCase().startsWith(title.toLowerCase()) ||
          leadSource.contains('http://') ||
          leadSource.contains('https://');

      final publishedAt = _parseRssDate(pubRaw);
      final category = _mapCategory('$title $leadSource');
      final cleanBody = descIsRedundant
          ? '$title — ${category.label} report from $resolvedSource.'
          : leadSource;
      final cleanExcerpt = descIsRedundant
          ? '${category.label} briefing · Reported by $resolvedSource.'
          : leadSource;

      parsed.add(
        NewsArticleModel(
          id: 'rss_${link.hashCode.abs()}',
          category: category,
          headline: title,
          excerpt: cleanExcerpt,
          source: resolvedSource,
          author: resolvedSource,
          publishedAt: publishedAt,
          publishTimeLabel: _relativeLabel(publishedAt),
          readTimeMinutes: 2,
          bodyParagraphs: [cleanBody],
          keyTakeaways: [cleanExcerpt],
          relatedCircularId: '',
          keywords: [category.label],
          contentMarkdown: cleanBody,
          sourceUrl: link.startsWith('http') ? link : null,
          imageUrl: imageUrl,
        ),
      );
      if (parsed.length >= 10) break;
    }
    return parsed;
  }

  String? _extractImageAttr(String block) {
    final m = RegExp(
      r'<(?:media:content|media:thumbnail|enclosure)\b[^>]*\burl=["\x27](https?://[^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(block);
    return sanitizeImageUrl(m?.group(1));
  }

  String _extractTag(String block, String tag) {
    final m = RegExp(
      '<$tag(?:\\s[^>]*)?>([\\s\\S]*?)</$tag>',
      caseSensitive: false,
    ).firstMatch(block);
    return m?.group(1) ?? '';
  }

  static bool isStrictlyBankingRelevant(String text) {
    final lower = ' ${sanitizeHtmlToPlainText(text).toLowerCase()} ';
    return _strictBankingKeywords.any(lower.contains);
  }

  DateTime _parseRssDate(String raw) {
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toLocal();

    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };
    final rfc = RegExp(
      r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})',
    ).firstMatch(raw);
    if (rfc != null) {
      final d = int.tryParse(rfc.group(1)!) ?? 1;
      final mon = months[rfc.group(2)!.toLowerCase()] ?? 1;
      final y = int.tryParse(rfc.group(3)!) ?? DateTime.now().year;
      final hh = int.tryParse(rfc.group(4)!) ?? 0;
      final mm = int.tryParse(rfc.group(5)!) ?? 0;
      final ss = int.tryParse(rfc.group(6)!) ?? 0;
      return DateTime.utc(y, mon, d, hh, mm, ss).toLocal();
    }
    return DateTime.now();
  }

  NewsArticleModel _mapArticleRow(Map<String, dynamic> row) {
    final title = sanitizeHtmlToPlainText(row['title'] as String? ?? '');
    final mockMatch = _findMockByTitle(title);
    final rawCat = row['category'] as String? ?? '';
    final category = _mapCategory(rawCat.toLowerCase());
    final publishedAt =
        DateTime.tryParse(row['published_at'] as String? ?? '') ??
            DateTime.now();

    final rawMarkdown = row['content_markdown'] as String? ?? '';
    final linkMatch =
        RegExp(r'Original link:\s*(https?://\S+)').firstMatch(rawMarkdown);
    final extractedUrl =
        (row['source_url'] as String?)?.trim() ?? linkMatch?.group(1)?.trim();
    final strippedMarkdown = rawMarkdown
        .replaceAll(RegExp(r'\n*Source:.*\n*Original link:\s*https?://\S+'), '')
        .trim();
    var cleanedMarkdown = sanitizeHtmlToPlainText(strippedMarkdown);
    if (cleanedMarkdown.contains('Use the in-app Source WebView')) {
      cleanedMarkdown = '$title (${rawCat.isNotEmpty ? rawCat : category.label}).';
    }

    final paragraphs = cleanedMarkdown
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);

    final rawTakeaways = row['key_takeaways'];
    final takeaways = rawTakeaways is List && rawTakeaways.isNotEmpty
        ? rawTakeaways
            .map((e) => sanitizeHtmlToPlainText(e.toString()))
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : (mockMatch?.keyTakeaways ??
            (paragraphs.isNotEmpty ? [paragraphs.first] : const <String>[]));

    return NewsArticleModel(
      id: row['id'] as String? ?? mockMatch?.id ?? title,
      category: category,
      headline: title,
      excerpt: paragraphs.isNotEmpty
          ? paragraphs.first
          : (mockMatch?.excerpt ?? ''),
      source: sanitizeHtmlToPlainText(
        row['source_name'] as String? ?? 'Bangladesh Banking Desk',
      ),
      author: mockMatch?.author ?? 'Editorial Desk',
      publishedAt: publishedAt,
      publishTimeLabel: _relativeLabel(publishedAt),
      readTimeMinutes: (row['read_time_minutes'] as int?) ?? 3,
      bodyParagraphs:
          paragraphs.isNotEmpty ? paragraphs : (mockMatch?.bodyParagraphs ?? []),
      keyTakeaways: takeaways,
      relatedCircularId: (row['related_circular_id'] as String?) ??
          (mockMatch?.relatedCircularId ?? ''),
      keywords: mockMatch?.keywords ??
          [if (rawCat.isNotEmpty) rawCat else category.label],
      contentMarkdown: cleanedMarkdown.isNotEmpty ? cleanedMarkdown : null,
      sourceUrl: (extractedUrl != null && extractedUrl.startsWith('http'))
          ? extractedUrl
          : null,
      imageUrl: sanitizeImageUrl(row['image_url'] as String?),
      language: row['language'] as String?,
      rawCategoryLabel: rawCat.isNotEmpty ? rawCat : null,
      isFeatured: (row['is_featured'] as bool?) ?? (mockMatch?.isFeatured ?? false),
    );
  }

  NewsCategory _mapCategory(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('forex') ||
        lower.contains('fx') ||
        lower.contains('remittance') ||
        lower.contains('dollar') ||
        lower.contains('রিজার্ভ') ||
        lower.contains('রেমিট্যান্স')) {
      return NewsCategory.forex;
    }
    if (lower.contains('payment') ||
        lower.contains('mfs') ||
        lower.contains('qr') ||
        lower.contains('bkash') ||
        lower.contains('nagad')) {
      return NewsCategory.payments;
    }
    if (lower.contains('sme') || lower.contains('credit') || lower.contains('ঋণ')) {
      return NewsCategory.creditSme;
    }
    if (lower.contains('monetary') ||
        lower.contains('central bank') ||
        lower.contains('macro') ||
        lower.contains('policy') ||
        lower.contains('repo') ||
        lower.contains('মুদ্রানীতি') ||
        lower.contains('সুদ')) {
      return NewsCategory.monetaryPolicy;
    }
    return NewsCategory.bankingRegulation;
  }

  NewsArticleModel? _findMockByTitle(String title) {
    for (final a in MockNewsData.articles) {
      if (a.headline.toLowerCase() == title.toLowerCase()) return a;
    }
    return null;
  }

  String _relativeLabel(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes.clamp(1, 59)}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }
}
