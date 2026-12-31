import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/repositories_provider.dart';
import '../../../core/services/supabase_config.dart';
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

/// Server-side paginated state for the News feed (`50 | 100 | 200`).
@immutable
class PaginatedNewsState {
  const PaginatedNewsState({
    required this.items,
    required this.totalCount,
    this.page = 1,
    this.pageSize = 50,
    this.isLoading = false,
  });

  final List<NewsArticleModel> items;
  final int totalCount;
  final int page;
  final int pageSize;
  final bool isLoading;

  int get totalPages => totalCount <= 0 ? 1 : (totalCount / pageSize).ceil();

  PaginatedNewsState copyWith({
    List<NewsArticleModel>? items,
    int? totalCount,
    int? page,
    int? pageSize,
    bool? isLoading,
  }) {
    return PaginatedNewsState(
      items: items ?? this.items,
      totalCount: totalCount ?? this.totalCount,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class PaginatedNewsNotifier extends Notifier<PaginatedNewsState> {
  int _pageSize = 50;
  int _requestToken = 0;

  @override
  PaginatedNewsState build() {
    final query = ref.watch(newsSearchQueryProvider);
    final lang = ref.watch(newsLanguageFilterProvider);
    final chip = ref.watch(newsCategoryFilterProvider);

    final initialFiltered = MockNewsData.articles
        .where(
          (a) =>
              a.matchesLanguage(lang) &&
              a.matchesFilterChip(chip) &&
              a.matchesQuery(query),
        )
        .toList(growable: false)
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    final initialSlice = initialFiltered.take(_pageSize).toList(growable: false);
    Future.microtask(
      () => _fetchPage(
        page: 1,
        pageSize: _pageSize,
        language: lang,
        categoryChip: chip,
        searchQuery: query,
        showSkeleton: SupabaseConfig.isConfigured,
      ),
    );

    return PaginatedNewsState(
      items: initialSlice,
      totalCount: initialFiltered.length,
      page: 1,
      pageSize: _pageSize,
      isLoading: SupabaseConfig.isConfigured,
    );
  }

  Future<void> _fetchPage({
    required int page,
    required int pageSize,
    required NewsLanguageFilter language,
    required NewsFilterChip categoryChip,
    required String searchQuery,
    required bool showSkeleton,
  }) async {
    final token = ++_requestToken;
    if (showSkeleton) {
      state = state.copyWith(isLoading: true, page: page, pageSize: pageSize);
    }

    final repo = ref.read(newsRepositoryProvider);
    final result = await repo.fetchArticlesPage(
      page: page,
      pageSize: pageSize,
      language: language,
      categoryChip: categoryChip,
      searchQuery: searchQuery,
    );

    if (token != _requestToken) return;
    state = PaginatedNewsState(
      items: result.items,
      totalCount: result.totalCount,
      page: result.page,
      pageSize: result.pageSize,
      isLoading: false,
    );
  }

  Future<void> goToPage(int page) async {
    final clamped = page.clamp(1, state.totalPages);
    await _fetchPage(
      page: clamped,
      pageSize: state.pageSize,
      language: ref.read(newsLanguageFilterProvider),
      categoryChip: ref.read(newsCategoryFilterProvider),
      searchQuery: ref.read(newsSearchQueryProvider),
      showSkeleton: SupabaseConfig.isConfigured,
    );
  }

  Future<void> setPageSize(int newSize) async {
    if (newSize == _pageSize) return;
    _pageSize = newSize;
    await _fetchPage(
      page: 1,
      pageSize: newSize,
      language: ref.read(newsLanguageFilterProvider),
      categoryChip: ref.read(newsCategoryFilterProvider),
      searchQuery: ref.read(newsSearchQueryProvider),
      showSkeleton: SupabaseConfig.isConfigured,
    );
  }

  Future<int> refresh({bool includeRss = true}) async {
    final repo = ref.read(newsRepositoryProvider);
    final language = ref.read(newsLanguageFilterProvider);
    final categoryChip = ref.read(newsCategoryFilterProvider);
    final searchQuery = ref.read(newsSearchQueryProvider);

    final results = await Future.wait([
      repo.fetchArticlesPage(
        page: 1,
        pageSize: state.pageSize,
        language: language,
        categoryChip: categoryChip,
        searchQuery: searchQuery,
      ),
      if (includeRss)
        repo.fetchLiveRssArticles()
      else
        Future.value(const <NewsArticleModel>[]),
      ref.read(newsArticlesProvider.notifier).refresh(includeRss: includeRss),
    ]);

    final pageRes = results[0] as dynamic;
    final List<NewsArticleModel> dbItems =
        List<NewsArticleModel>.from(pageRes.items as List<NewsArticleModel>);
    final liveRss = (results[1] as List<NewsArticleModel>).where(
      (a) =>
          a.matchesLanguage(language) &&
          a.matchesFilterChip(categoryChip) &&
          a.matchesQuery(searchQuery),
    );

    final seenHeadlines =
        dbItems.map((e) => e.headline.trim().toLowerCase()).toSet();
    final fresh = <NewsArticleModel>[];
    for (final item in liveRss) {
      final key = item.headline.trim().toLowerCase();
      if (key.isEmpty || !seenHeadlines.add(key)) continue;
      fresh.add(item);
    }
    fresh.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    final merged = [...fresh, ...dbItems];
    final total = (pageRes.totalCount as int) + fresh.length;
    state = PaginatedNewsState(
      items: merged,
      totalCount: total > 0 ? total : merged.length,
      page: 1,
      pageSize: state.pageSize,
      isLoading: false,
    );
    return state.totalCount;
  }
}

final paginatedNewsProvider =
    NotifierProvider<PaginatedNewsNotifier, PaginatedNewsState>(
  PaginatedNewsNotifier.new,
);
