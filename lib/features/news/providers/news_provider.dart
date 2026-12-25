import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../data/mock_news_data.dart';
import '../models/news_article_model.dart';

/// Holds live Supabase + RSS + cached 30-article news feed, starting
/// immediately with offline cache / `MockNewsData.articles`.
class NewsArticlesNotifier extends Notifier<List<NewsArticleModel>> {
  @override
  List<NewsArticleModel> build() {
    Future.microtask(_warmFromCacheThenFetch);
    return MockNewsData.articles;
  }

  Future<void> _warmFromCacheThenFetch() async {
    final repo = ref.read(newsRepositoryProvider);
    final cached = await repo.readCachedArticles();
    if (cached.isNotEmpty) {
      state = cached;
    }
    await refresh(includeRss: false);
  }

  Future<int> refresh({bool includeRss = true}) async {
    final repo = ref.read(newsRepositoryProvider);
    final articles = await repo.fetchArticles(
      includeRssFallback: includeRss,
    );
    state = articles;
    return articles.length;
  }
}

final newsArticlesProvider =
    NotifierProvider<NewsArticlesNotifier, List<NewsArticleModel>>(
  NewsArticlesNotifier.new,
);

class NewsSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String value) => state = value;
  void clear() => state = '';
}

final newsSearchQueryProvider =
    NotifierProvider<NewsSearchQueryNotifier, String>(
  NewsSearchQueryNotifier.new,
);

class NewsLanguageFilterNotifier extends Notifier<NewsLanguageFilter> {
  @override
  NewsLanguageFilter build() => NewsLanguageFilter.all;

  void select(NewsLanguageFilter value) => state = value;
}

final newsLanguageFilterProvider =
    NotifierProvider<NewsLanguageFilterNotifier, NewsLanguageFilter>(
  NewsLanguageFilterNotifier.new,
);

class NewsCategoryFilterNotifier extends Notifier<NewsFilterChip> {
  @override
  NewsFilterChip build() => NewsFilterChip.all;

  void select(NewsFilterChip value) => state = value;
}

final newsCategoryFilterProvider =
    NotifierProvider<NewsCategoryFilterNotifier, NewsFilterChip>(
  NewsCategoryFilterNotifier.new,
);

final filteredNewsArticlesProvider = Provider<List<NewsArticleModel>>((ref) {
  final articles = ref.watch(newsArticlesProvider);
  final query = ref.watch(newsSearchQueryProvider);
  final lang = ref.watch(newsLanguageFilterProvider);
  final chip = ref.watch(newsCategoryFilterProvider);

  return articles
      .where(
        (a) =>
            a.matchesLanguage(lang) &&
            a.matchesFilterChip(chip) &&
            a.matchesQuery(query),
      )
      .toList(growable: false);
});
