import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../circulars/models/circular_model.dart';
import '../../circulars/providers/circulars_provider.dart';
import '../../news/models/news_article_model.dart';
import '../../news/providers/news_provider.dart';

/// Search scope controlled by the segmented switcher.
enum SearchScope {
  all('All'),
  circulars('Circulars'),
  news('News');

  const SearchScope(this.label);

  final String label;
}

/// Date range presets inside the Advanced Filter bottom sheet.
enum SearchDatePreset {
  any('Any Time'),
  last7Days('Last 7 Days'),
  last30Days('Last 30 Days'),
  thisYear('This Year'),
  custom('Custom');

  const SearchDatePreset(this.label);

  final String label;
}

@immutable
class SearchFilters {
  const SearchFilters({
    this.departments = const {},
    this.datePreset = SearchDatePreset.any,
    this.customDateRange,
    this.activeOnly = false,
    this.hasDeadline = false,
    this.amendedOnly = false,
  });

  final Set<BbDepartment> departments;
  final SearchDatePreset datePreset;
  final DateTimeRange? customDateRange;
  final bool activeOnly;
  final bool hasDeadline;
  final bool amendedOnly;

  int get activeFilterCount {
    var count = 0;
    if (departments.isNotEmpty) count += departments.length;
    if (datePreset != SearchDatePreset.any) count += 1;
    if (activeOnly) count += 1;
    if (hasDeadline) count += 1;
    if (amendedOnly) count += 1;
    return count;
  }

  bool get hasAny => activeFilterCount > 0;

  SearchFilters copyWith({
    Set<BbDepartment>? departments,
    SearchDatePreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    bool? activeOnly,
    bool? hasDeadline,
    bool? amendedOnly,
  }) {
    return SearchFilters(
      departments: departments ?? this.departments,
      datePreset: datePreset ?? this.datePreset,
      customDateRange:
          clearCustomDateRange ? null : (customDateRange ?? this.customDateRange),
      activeOnly: activeOnly ?? this.activeOnly,
      hasDeadline: hasDeadline ?? this.hasDeadline,
      amendedOnly: amendedOnly ?? this.amendedOnly,
    );
  }
}

@immutable
class SearchState {
  const SearchState({
    this.query = '',
    this.scope = SearchScope.all,
    this.filters = const SearchFilters(),
    this.recentSearches = const [
      'BRPD 14',
      'LC',
      'NPL',
      'Loan Classification',
      'BanglaQR',
      'CRR',
    ],
  });

  final String query;
  final SearchScope scope;
  final SearchFilters filters;
  final List<String> recentSearches;

  SearchState copyWith({
    String? query,
    SearchScope? scope,
    SearchFilters? filters,
    List<String>? recentSearches,
  }) {
    return SearchState(
      query: query ?? this.query,
      scope: scope ?? this.scope,
      filters: filters ?? this.filters,
      recentSearches: recentSearches ?? this.recentSearches,
    );
  }
}

class SearchNotifier extends Notifier<SearchState> {
  @override
  SearchState build() => const SearchState();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setScope(SearchScope scope) {
    state = state.copyWith(scope: scope);
  }

  void setFilters(SearchFilters filters) {
    state = state.copyWith(filters: filters);
  }

  void resetFilters() {
    state = state.copyWith(filters: const SearchFilters());
  }

  void recordRecent(String term) {
    final clean = term.trim();
    if (clean.isEmpty) return;
    final next = [
      clean,
      ...state.recentSearches
          .where((t) => t.toLowerCase() != clean.toLowerCase()),
    ].take(8).toList(growable: false);
    state = state.copyWith(recentSearches: next);
  }

  void clearRecentSearches() {
    state = state.copyWith(recentSearches: const []);
  }
}

final searchProvider = NotifierProvider<SearchNotifier, SearchState>(
  SearchNotifier.new,
);

@immutable
class SearchResults {
  const SearchResults({
    required this.circulars,
    required this.articles,
  });

  final List<CircularModel> circulars;
  final List<NewsArticleModel> articles;

  int get totalCount => circulars.length + articles.length;
  bool get isEmpty => totalCount == 0;
}

/// Anchored reference date matching the app's mock snapshot (`24 Dec 2026`).
final _referenceToday = DateTime(2026, 12, 24);

bool _matchesDatePreset(DateTime date, SearchFilters filters) {
  final day = DateTime(date.year, date.month, date.day);
  return switch (filters.datePreset) {
    SearchDatePreset.any => true,
    SearchDatePreset.last7Days =>
      !day.isBefore(_referenceToday.subtract(const Duration(days: 7))),
    SearchDatePreset.last30Days =>
      !day.isBefore(_referenceToday.subtract(const Duration(days: 30))),
    SearchDatePreset.thisYear => day.year == _referenceToday.year,
    SearchDatePreset.custom => filters.customDateRange == null
        ? true
        : (!day.isBefore(DateTime(
              filters.customDateRange!.start.year,
              filters.customDateRange!.start.month,
              filters.customDateRange!.start.day,
            )) &&
            !day.isAfter(DateTime(
              filters.customDateRange!.end.year,
              filters.customDateRange!.end.month,
              filters.customDateRange!.end.day,
            ))),
  };
}

/// Normalizes text so queries like `"BRPD 14"` match `"BRPD Circular No. 14"`.
bool _matchesQuery(String rawQuery, Iterable<String> fields) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return true;
  final tokens = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final haystack = fields.join(' ').toLowerCase();
  return tokens.every(haystack.contains);
}

final searchResultsProvider = Provider<SearchResults>((ref) {
  final search = ref.watch(searchProvider);
  final sourceCirculars = ref.watch(circularsDataProvider);
  final sourceArticles = ref.watch(newsArticlesProvider);
  final q = search.query;
  final f = search.filters;

  final circulars = search.scope == SearchScope.news
      ? const <CircularModel>[]
      : sourceCirculars.where((c) {
          if (f.departments.isNotEmpty &&
              !f.departments.contains(c.department)) {
            return false;
          }
          if (!_matchesDatePreset(c.issueDate, f)) return false;
          if (f.activeOnly && c.status == CircularStatus.superseded) {
            return false;
          }
          if (f.hasDeadline && !c.hasDeadline) return false;
          if (f.amendedOnly && !c.isAmendedTag) return false;

          return _matchesQuery(q, [
            c.circularNumber,
            c.department.code,
            c.department.fullName,
            c.title,
            c.summary,
            ...c.keywords,
          ]);
        }).toList(growable: false);

  final articles = search.scope == SearchScope.circulars
      ? const <NewsArticleModel>[]
      : sourceArticles.where((a) {
          CircularModel? linked;
          for (final c in sourceCirculars) {
            if (c.id == a.relatedCircularId) {
              linked = c;
              break;
            }
          }
          if (f.departments.isNotEmpty &&
              (linked == null || !f.departments.contains(linked.department))) {
            return false;
          }
          if (!_matchesDatePreset(a.publishedAt, f)) return false;
          if (f.hasDeadline && (linked == null || !linked.hasDeadline)) {
            return false;
          }
          if (f.amendedOnly && (linked == null || !linked.isAmendedTag)) {
            return false;
          }

          return _matchesQuery(q, [
            a.headline,
            a.excerpt,
            a.source,
            a.category.label,
            ...a.keywords,
            if (linked != null) linked.circularNumber,
          ]);
        }).toList(growable: false);

  return SearchResults(circulars: circulars, articles: articles);
});
