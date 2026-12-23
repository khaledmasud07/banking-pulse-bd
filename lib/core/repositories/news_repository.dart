import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/news/data/mock_news_data.dart';
import '../../features/news/models/news_article_model.dart';
import '../services/supabase_config.dart';

/// Fetches banking news briefings from Supabase `news_articles`, automatically
/// falling back to `MockNewsData.articles` when unconfigured or offline.
class NewsRepository {
  NewsRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  Future<List<NewsArticleModel>> fetchArticles() async {
    final client = _client;
    if (client == null) return MockNewsData.articles;

    try {
      final rows = await client
          .from('news_articles')
          .select()
          .order('published_at', ascending: false);

      if (rows.isEmpty) return MockNewsData.articles;

      return rows
          .map((r) => _mapArticleRow(Map<String, dynamic>.from(r)))
          .toList(growable: false);
    } catch (_) {
      return MockNewsData.articles;
    }
  }

  NewsArticleModel _mapArticleRow(Map<String, dynamic> row) {
    final title = row['title'] as String? ?? '';
    final mockMatch = _findMockByTitle(title);
    final rawCategory = (row['category'] as String? ?? '').toLowerCase();
    final category = _mapCategory(rawCategory);
    final publishedAt =
        DateTime.tryParse(row['published_at'] as String? ?? '') ??
            DateTime.now();

    final markdown = row['content_markdown'] as String? ?? '';
    final paragraphs = markdown
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);

    return NewsArticleModel(
      id: row['id'] as String? ?? mockMatch?.id ?? title,
      category: category,
      headline: title,
      excerpt: paragraphs.isNotEmpty
          ? paragraphs.first
          : (mockMatch?.excerpt ?? ''),
      source: row['source_name'] as String? ?? 'Bangladesh Banking Desk',
      author: mockMatch?.author ?? 'Editorial Desk',
      publishedAt: publishedAt,
      publishTimeLabel: _relativeLabel(publishedAt),
      readTimeMinutes: (row['read_time_minutes'] as int?) ?? 3,
      bodyParagraphs:
          paragraphs.isNotEmpty ? paragraphs : (mockMatch?.bodyParagraphs ?? []),
      keyTakeaways: mockMatch?.keyTakeaways ??
          (paragraphs.isNotEmpty ? [paragraphs.first] : const []),
      relatedCircularId: (row['related_circular_id'] as String?) ??
          (mockMatch?.relatedCircularId ?? ''),
      keywords: mockMatch?.keywords ?? [category.label],
      isFeatured: mockMatch?.isFeatured ?? false,
    );
  }

  NewsCategory _mapCategory(String raw) {
    if (raw.contains('forex') || raw.contains('fx')) return NewsCategory.forex;
    if (raw.contains('payment') || raw.contains('mfs') || raw.contains('qr')) {
      return NewsCategory.payments;
    }
    if (raw.contains('sme') || raw.contains('credit')) {
      return NewsCategory.creditSme;
    }
    if (raw.contains('monetary') || raw.contains('policy')) {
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
