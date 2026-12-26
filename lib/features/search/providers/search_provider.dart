import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/repositories_provider.dart';
import '../../../core/widgets/highlighted_text.dart';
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
    this.selectedDepartment,
    this.fromDate,
    this.toDate,
    this.scope = SearchScope.all,
    this.filters = const SearchFilters(),
    this.isSearchingRemote = false,
    this.remoteCirculars,
    this.remoteCircularTotalCount,
    this.remoteArticles,
    this.remoteArticleTotalCount,
    this.recentSearches = const [
      'CMSME',
      'Master',
      'BRPD 14',
      'Loan Classification',
      'NPL',
      'BanglaQR',
    ],
  });

  final String query;
  final BbDepartment? selectedDepartment;
  final DateTime? fromDate;
  final DateTime? toDate;
  final SearchScope scope;
  final SearchFilters filters;
  final bool isSearchingRemote;
  final List<CircularModel>? remoteCirculars;
  final int? remoteCircularTotalCount;
  final List<NewsArticleModel>? remoteArticles;
  final int? remoteArticleTotalCount;
  final List<String> recentSearches;

  bool get hasDirectCriteria =>
      query.trim().isNotEmpty ||
      selectedDepartment != null ||
      fromDate != null ||
      toDate != null ||
      filters.hasAny;

  SearchState copyWith({
    String? query,
    BbDepartment? selectedDepartment,
    bool clearDepartment = false,
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
    SearchScope? scope,
    SearchFilters? filters,
    bool? isSearchingRemote,
    List<CircularModel>? remoteCirculars,
    int? remoteCircularTotalCount,
    bool clearRemoteCirculars = false,
    List<NewsArticleModel>? remoteArticles,
    int? remoteArticleTotalCount,
    bool clearRemoteArticles = false,
    List<String>? recentSearches,
  }) {
    return SearchState(
      query: query ?? this.query,
      selectedDepartment:
          clearDepartment ? null : (selectedDepartment ?? this.selectedDepartment),
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      scope: scope ?? this.scope,
      filters: filters ?? this.filters,
      isSearchingRemote: isSearchingRemote ?? this.isSearchingRemote,
      remoteCirculars: clearRemoteCirculars
          ? null
          : (remoteCirculars ?? this.remoteCirculars),
      remoteCircularTotalCount: clearRemoteCirculars
          ? null
          : (remoteCircularTotalCount ?? this.remoteCircularTotalCount),
      remoteArticles:
          clearRemoteArticles ? null : (remoteArticles ?? this.remoteArticles),
      remoteArticleTotalCount: clearRemoteArticles
          ? null
          : (remoteArticleTotalCount ?? this.remoteArticleTotalCount),
      recentSearches: recentSearches ?? this.recentSearches,
    );
  }
}

class SearchNotifier extends Notifier<SearchState> {
  int _requestId = 0;

  @override
  SearchState build() => const SearchState();

  void setQuery(String query) {
    state = state.copyWith(query: query);
    executeRemoteSearch();
  }

  void setDepartment(BbDepartment? department) {
    if (department == null) {
      state = state.copyWith(clearDepartment: true);
    } else {
      state = state.copyWith(selectedDepartment: department);
    }
    executeRemoteSearch();
  }

  void setFromDate(DateTime? date) {
    if (date == null) {
      state = state.copyWith(clearFromDate: true);
    } else {
      state = state.copyWith(fromDate: date);
    }
    executeRemoteSearch();
  }

  void setToDate(DateTime? date) {
    if (date == null) {
      state = state.copyWith(clearToDate: true);
    } else {
      state = state.copyWith(toDate: date);
    }
    executeRemoteSearch();
  }

  void setScope(SearchScope scope) {
    state = state.copyWith(scope: scope);
    if (state.hasDirectCriteria) {
      executeRemoteSearch();
    }
  }

  void setFilters(SearchFilters filters) {
    state = state.copyWith(filters: filters);
    executeRemoteSearch();
  }

  void resetAllCriteria() {
    state = state.copyWith(
      query: '',
      clearDepartment: true,
      clearFromDate: true,
      clearToDate: true,
      filters: const SearchFilters(),
      clearRemoteCirculars: true,
      clearRemoteArticles: true,
      isSearchingRemote: false,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      filters: const SearchFilters(),
      clearDepartment: true,
      clearFromDate: true,
      clearToDate: true,
    );
    executeRemoteSearch();
  }

  DateTime? _effectiveFromDate(SearchState s) {
    final presetStart = switch (s.filters.datePreset) {
      SearchDatePreset.any => null,
      SearchDatePreset.last7Days =>
        DateTime.now().subtract(const Duration(days: 7)),
      SearchDatePreset.last30Days =>
        DateTime.now().subtract(const Duration(days: 30)),
      SearchDatePreset.thisYear => DateTime(DateTime.now().year, 1, 1),
      SearchDatePreset.custom => s.filters.customDateRange?.start,
    };
    if (s.fromDate == null) return presetStart;
    if (presetStart == null) return s.fromDate;
    return s.fromDate!.isAfter(presetStart) ? s.fromDate : presetStart;
  }

  DateTime? _effectiveToDate(SearchState s) {
    final presetEnd = s.filters.datePreset == SearchDatePreset.custom
        ? s.filters.customDateRange?.end
        : null;
    if (s.toDate == null) return presetEnd;
    if (presetEnd == null) return s.toDate;
    return s.toDate!.isBefore(presetEnd) ? s.toDate : presetEnd;
  }

  /// Queries Supabase directly across ALL 2010–2026 circulars and ALL archived
  /// news articles (never limited to the local 50-item feed slice).
  Future<void> executeRemoteSearch() async {
    final current = state;
    if (!current.hasDirectCriteria) {
      state = state.copyWith(
        clearRemoteCirculars: true,
        clearRemoteArticles: true,
        isSearchingRemote: false,
      );
      return;
    }

    final reqId = ++_requestId;
    state = state.copyWith(isSearchingRemote: true);

    final effectiveFrom = _effectiveFromDate(current);
    final effectiveTo = _effectiveToDate(current);
    final circRepo = ref.read(circularsRepositoryProvider);
    final newsRepo = ref.read(newsRepositoryProvider);

    final searchCircularsFuture = current.scope == SearchScope.news
        ? Future.value(null)
        : circRepo.searchCircularsDetailed(
            department: current.selectedDepartment,
            departments: current.filters.departments,
            keyword: current.query,
            fromDate: effectiveFrom,
            toDate: effectiveTo,
            activeOnly: current.filters.activeOnly,
            hasDeadline: current.filters.hasDeadline,
            amendedOnly: current.filters.amendedOnly,
          );

    final searchNewsFuture = current.scope == SearchScope.circulars
        ? Future.value(null)
        : newsRepo.searchArticles(
            query: current.query,
            fromDate: effectiveFrom,
            toDate: effectiveTo,
          );

    final circResult = await searchCircularsFuture;
    final newsResult = await searchNewsFuture;

    if (reqId != _requestId) return;
    state = state.copyWith(
      remoteCirculars: circResult?.items,
      remoteCircularTotalCount: circResult?.totalCount,
      remoteArticles: newsResult?.items,
      remoteArticleTotalCount: newsResult?.totalCount,
      isSearchingRemote: false,
      clearRemoteCirculars: current.scope == SearchScope.news,
      clearRemoteArticles: current.scope == SearchScope.circulars,
    );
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
    this.remoteCircularCount,
    this.remoteArticleCount,
  });

  final List<CircularModel> circulars;
  final List<NewsArticleModel> articles;
  final int? remoteCircularCount;
  final int? remoteArticleCount;

  int get circularTotal => remoteCircularCount ?? circulars.length;
  int get articleTotal => remoteArticleCount ?? articles.length;
  int get totalCount => circularTotal + articleTotal;
  bool get isEmpty => circulars.isEmpty && articles.isEmpty;
}

final _referenceToday = DateTime(2026, 12, 26);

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

bool _matchesQuery(String rawQuery, Iterable<String> fields) {
  final tokens = SearchQueryHelper.tokenize(rawQuery);
  if (tokens.isEmpty) return true;
  final haystack = fields.join(' ').toLowerCase();
  return tokens.every((t) => haystack.contains(t.toLowerCase()));
}

final searchResultsProvider = Provider<SearchResults>((ref) {
  final search = ref.watch(searchProvider);
  final localCirculars = ref.watch(circularsDataProvider);
  final usingRemoteCirculars = search.remoteCirculars != null;
  final List<CircularModel> sourceCirculars =
      search.remoteCirculars ?? localCirculars;
  final localArticles = ref.watch(newsArticlesProvider);
  final usingRemoteArticles = search.remoteArticles != null;
  final List<NewsArticleModel> sourceArticles =
      search.remoteArticles ?? localArticles;
  final q = search.query;
  final f = search.filters;

  final circulars = search.scope == SearchScope.news
      ? const <CircularModel>[]
      : usingRemoteCirculars
          ? sourceCirculars
          : sourceCirculars.where((c) {
              if (search.selectedDepartment != null &&
                  c.department != search.selectedDepartment) {
                return false;
              }
              if (f.departments.isNotEmpty &&
                  !f.departments.contains(c.department)) {
                return false;
              }
              if (search.fromDate != null) {
                final start = DateTime(
                  search.fromDate!.year,
                  search.fromDate!.month,
                  search.fromDate!.day,
                );
                if (c.issueDate.isBefore(start)) return false;
              }
              if (search.toDate != null) {
                final end = DateTime(
                  search.toDate!.year,
                  search.toDate!.month,
                  search.toDate!.day,
                  23,
                  59,
                  59,
                );
                if (c.issueDate.isAfter(end)) return false;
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
      : usingRemoteArticles
          ? sourceArticles
          : sourceArticles.where((a) {
              if (search.fromDate != null &&
                  a.publishedAt.isBefore(search.fromDate!)) {
                return false;
              }
              if (search.toDate != null &&
                  a.publishedAt.isAfter(
                    DateTime(
                      search.toDate!.year,
                      search.toDate!.month,
                      search.toDate!.day,
                      23,
                      59,
                      59,
                    ),
                  )) {
                return false;
              }
              if (!_matchesDatePreset(a.publishedAt, f)) return false;
              return _matchesQuery(q, [
                a.headline,
                a.excerpt,
                a.contentMarkdown ?? '',
                a.source,
                a.category.label,
                ...a.keywords,
              ]);
            }).toList(growable: false);

  return SearchResults(
    circulars: circulars,
    articles: articles,
    remoteCircularCount: search.scope == SearchScope.news
        ? 0
        : search.remoteCircularTotalCount,
    remoteArticleCount: search.scope == SearchScope.circulars
        ? 0
        : search.remoteArticleTotalCount,
  );
});
