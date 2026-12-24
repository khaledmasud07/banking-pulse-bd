import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/repositories_provider.dart';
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
    this.circularNoQuery = '',
    this.selectedDepartment,
    this.fromDate,
    this.toDate,
    this.scope = SearchScope.all,
    this.filters = const SearchFilters(),
    this.isSearchingRemote = false,
    this.remoteCirculars,
    this.recentSearches = const [
      'BRPD',
      'LC',
      'NPL',
      'Loan Classification',
      'BanglaQR',
      'CRR',
    ],
  });

  final String query;
  final String circularNoQuery;
  final BbDepartment? selectedDepartment;
  final DateTime? fromDate;
  final DateTime? toDate;
  final SearchScope scope;
  final SearchFilters filters;
  final bool isSearchingRemote;
  final List<CircularModel>? remoteCirculars;
  final List<String> recentSearches;

  bool get hasDirectCriteria =>
      query.trim().isNotEmpty ||
      circularNoQuery.trim().isNotEmpty ||
      selectedDepartment != null ||
      fromDate != null ||
      toDate != null ||
      filters.hasAny;

  SearchState copyWith({
    String? query,
    String? circularNoQuery,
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
    bool clearRemoteCirculars = false,
    List<String>? recentSearches,
  }) {
    return SearchState(
      query: query ?? this.query,
      circularNoQuery: circularNoQuery ?? this.circularNoQuery,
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

  void setCircularNoQuery(String circularNo) {
    state = state.copyWith(circularNoQuery: circularNo);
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
  }

  void setFilters(SearchFilters filters) {
    state = state.copyWith(filters: filters);
    executeRemoteSearch();
  }

  void resetAllCriteria() {
    state = state.copyWith(
      query: '',
      circularNoQuery: '',
      clearDepartment: true,
      clearFromDate: true,
      clearToDate: true,
      filters: const SearchFilters(),
      clearRemoteCirculars: true,
      isSearchingRemote: false,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      filters: const SearchFilters(),
      clearDepartment: true,
      clearFromDate: true,
      clearToDate: true,
      circularNoQuery: '',
    );
    executeRemoteSearch();
  }

  /// Queries Supabase directly (`eq`, `ilike`, `gte`, `lte`) matching bb.org.bd.
  Future<void> executeRemoteSearch() async {
    final current = state;
    if (!current.hasDirectCriteria) {
      state = state.copyWith(
        clearRemoteCirculars: true,
        isSearchingRemote: false,
      );
      return;
    }

    final reqId = ++_requestId;
    state = state.copyWith(isSearchingRemote: true);

    final repo = ref.read(circularsRepositoryProvider);
    final results = await repo.searchCirculars(
      department: current.selectedDepartment,
      circularNo: current.circularNoQuery,
      keyword: current.query,
      fromDate: current.fromDate,
      toDate: current.toDate,
    );

    if (reqId != _requestId) return;
    state = state.copyWith(
      remoteCirculars: results,
      isSearchingRemote: false,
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
  });

  final List<CircularModel> circulars;
  final List<NewsArticleModel> articles;

  int get totalCount => circulars.length + articles.length;
  bool get isEmpty => totalCount == 0;
}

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

bool _matchesQuery(String rawQuery, Iterable<String> fields) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return true;
  final tokens = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final haystack = fields.join(' ').toLowerCase();
  return tokens.every(haystack.contains);
}

final searchResultsProvider = Provider<SearchResults>((ref) {
  final search = ref.watch(searchProvider);
  final localCirculars = ref.watch(circularsDataProvider);
  final List<CircularModel> sourceCirculars =
      search.remoteCirculars ?? localCirculars;
  final sourceArticles = ref.watch(newsArticlesProvider);
  final q = search.query;
  final noQ = search.circularNoQuery.trim().toLowerCase();
  final f = search.filters;

  final circulars = search.scope == SearchScope.news
      ? const <CircularModel>[]
      : sourceCirculars.where((c) {
          if (search.selectedDepartment != null &&
              c.department != search.selectedDepartment) {
            return false;
          }
          if (f.departments.isNotEmpty &&
              !f.departments.contains(c.department)) {
            return false;
          }
          if (noQ.isNotEmpty && !c.circularNumber.toLowerCase().contains(noQ)) {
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
            a.source,
            a.category.label,
            ...a.keywords,
          ]);
        }).toList(growable: false);

  return SearchResults(circulars: circulars, articles: articles);
});
