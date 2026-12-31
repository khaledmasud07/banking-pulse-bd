import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/notification_preferences_provider.dart';
import '../../../core/providers/repositories_provider.dart';
import '../../../core/repositories/circulars_repository.dart';
import '../../../core/services/circular_notification_service.dart';
import '../../../core/services/supabase_config.dart';
import '../../../core/widgets/ios_pagination_widgets.dart';
import '../data/mock_circulars_data.dart';
import '../models/circular_model.dart';

enum CircularsSegment {
  all('All Circulars'),
  master('Master Circulars');

  const CircularsSegment(this.label);

  final String label;
}

class CircularsRefreshResult {
  const CircularsRefreshResult({
    required this.totalCount,
    required this.newCirculars,
  });

  final int totalCount;
  final List<CircularModel> newCirculars;
}

/// Holds live Supabase circulars when configured, starting immediately with
/// `MockCircularsData.circulars` so UI renders without blocking or flickering.
class CircularsDataNotifier extends Notifier<List<CircularModel>> {
  @override
  List<CircularModel> build() {
    Future.microtask(refresh);
    return MockCircularsData.circulars;
  }

  /// Re-fetches fresh circulars from Supabase and optionally checks live `bb.org.bd`.
  Future<CircularsRefreshResult> refresh({bool includeLiveBb = false}) async {
    final previousIds = state.map((c) => c.id).toSet();
    final repo = ref.read(circularsRepositoryProvider);
    final items = await repo.fetchCirculars(includeLiveBb: includeLiveBb);
    final added = items
        .where((c) => !previousIds.contains(c.id))
        .toList(growable: false);
    state = items;
    final prefs = ref.read(notificationPreferencesProvider);
    await CircularNotificationService.instance.notifyForNewCirculars(
      items,
      prefs: prefs,
    );
    return CircularsRefreshResult(
      totalCount: items.length,
      newCirculars: added,
    );
  }
}

final circularsDataProvider =
    NotifierProvider<CircularsDataNotifier, List<CircularModel>>(
  CircularsDataNotifier.new,
);

class CircularsSegmentNotifier extends Notifier<CircularsSegment> {
  @override
  CircularsSegment build() => CircularsSegment.all;

  void select(CircularsSegment segment) {
    state = segment;
  }
}

final circularsSegmentProvider =
    NotifierProvider<CircularsSegmentNotifier, CircularsSegment>(
  CircularsSegmentNotifier.new,
);

/// Selected department filter on the Circulars tab (`null` means `All`).
class SelectedDepartmentNotifier extends Notifier<BbDepartment?> {
  @override
  BbDepartment? build() => null;

  void select(BbDepartment? department) {
    state = department;
  }
}

final selectedDepartmentProvider =
    NotifierProvider<SelectedDepartmentNotifier, BbDepartment?>(
  SelectedDepartmentNotifier.new,
);

/// Filtered list of Bangladesh Bank circulars sorted newest-first.
final filteredCircularsProvider = Provider<List<CircularModel>>((ref) {
  final selected = ref.watch(selectedDepartmentProvider);
  final source = ref.watch(circularsDataProvider);
  final all = List<CircularModel>.from(source)
    ..sort((a, b) => b.issueDate.compareTo(a.issueDate));

  if (selected == null) return all;
  return all.where((c) => c.department == selected).toList(growable: false);
});

/// Core pinned Master Circulars & Guidelines filtered optionally by department.
final masterCircularsProvider = Provider<List<CircularModel>>((ref) {
  final selected = ref.watch(selectedDepartmentProvider);
  final source = ref.watch(circularsDataProvider);
  final masters = source.where((c) => c.isMaster).toList()
    ..sort((a, b) => b.issueDate.compareTo(a.issueDate));

  if (selected == null) return masters;
  return masters.where((c) => c.department == selected).toList(growable: false);
});

/// Server-side paginated state for the Circulars feed (`50 | 100 | 200`).
@immutable
class PaginatedCircularsState {
  const PaginatedCircularsState({
    required this.items,
    required this.totalCount,
    this.page = 1,
    this.pageSize = 50,
    this.isLoading = false,
  });

  final List<CircularModel> items;
  final int totalCount;
  final int page;
  final int pageSize;
  final bool isLoading;

  int get totalPages => totalCount <= 0 ? 1 : (totalCount / pageSize).ceil();

  PaginatedCircularsState copyWith({
    List<CircularModel>? items,
    int? totalCount,
    int? page,
    int? pageSize,
    bool? isLoading,
  }) {
    return PaginatedCircularsState(
      items: items ?? this.items,
      totalCount: totalCount ?? this.totalCount,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class PaginatedCircularsNotifier extends Notifier<PaginatedCircularsState> {
  int _pageSize = 50;
  int _requestToken = 0;

  @override
  PaginatedCircularsState build() {
    final segment = ref.watch(circularsSegmentProvider);
    final dept = ref.watch(selectedDepartmentProvider);
    final masterOnly = segment == CircularsSegment.master;

    final initialFiltered = MockCircularsData.circulars.where((c) {
      if (dept != null && c.department != dept) return false;
      if (masterOnly && !c.isMaster) return false;
      return true;
    }).toList(growable: false)
      ..sort((a, b) => b.issueDate.compareTo(a.issueDate));

    final initialSlice = initialFiltered.take(_pageSize).toList(growable: false);
    Future.microtask(
      () => _fetchPage(
        page: 1,
        pageSize: _pageSize,
        department: dept,
        masterOnly: masterOnly,
        showSkeleton: SupabaseConfig.isConfigured,
      ),
    );

    return PaginatedCircularsState(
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
    required BbDepartment? department,
    required bool masterOnly,
    required bool showSkeleton,
  }) async {
    final token = ++_requestToken;
    if (showSkeleton) {
      state = state.copyWith(isLoading: true, page: page, pageSize: pageSize);
    }

    final repo = ref.read(circularsRepositoryProvider);
    final result = await repo.fetchCircularsPage(
      page: page,
      pageSize: pageSize,
      department: department,
      masterOnly: masterOnly,
    );

    if (token != _requestToken) return;
    state = PaginatedCircularsState(
      items: result.items,
      totalCount: result.totalCount,
      page: result.page,
      pageSize: result.pageSize,
      isLoading: false,
    );
  }

  Future<void> goToPage(int page) async {
    final clamped = page.clamp(1, state.totalPages);
    final segment = ref.read(circularsSegmentProvider);
    final dept = ref.read(selectedDepartmentProvider);
    await _fetchPage(
      page: clamped,
      pageSize: state.pageSize,
      department: dept,
      masterOnly: segment == CircularsSegment.master,
      showSkeleton: SupabaseConfig.isConfigured,
    );
  }

  Future<void> setPageSize(int newSize) async {
    if (newSize == _pageSize) return;
    _pageSize = newSize;
    final segment = ref.read(circularsSegmentProvider);
    final dept = ref.read(selectedDepartmentProvider);
    await _fetchPage(
      page: 1,
      pageSize: newSize,
      department: dept,
      masterOnly: segment == CircularsSegment.master,
      showSkeleton: SupabaseConfig.isConfigured,
    );
  }

  Future<CircularsRefreshResult> refresh() async {
    final repo = ref.read(circularsRepositoryProvider);
    final segment = ref.read(circularsSegmentProvider);
    final dept = ref.read(selectedDepartmentProvider);
    final masterOnly = segment == CircularsSegment.master;

    // Fetch Supabase paginated slice AND live bb.org.bd top circulars in parallel.
    final results = await Future.wait([
      ref.read(circularsDataProvider.notifier).refresh(includeLiveBb: true),
      repo.fetchCircularsPage(
        page: 1,
        pageSize: state.pageSize,
        department: dept,
        masterOnly: masterOnly,
      ),
      repo.fetchLiveBbRecentCirculars(),
    ]);

    final refreshResult = results[0] as CircularsRefreshResult;
    final pageResult = results[1] as PaginatedResult<CircularModel>;
    final liveItems = (results[2] as List<CircularModel>).where((c) {
      if (dept != null && c.department != dept) return false;
      if (masterOnly && !c.isMaster) return false;
      return true;
    }).toList(growable: false);

    final merged = CircularsRepository.mergeLiveAndStored(
      liveItems: liveItems,
      storedItems: pageResult.items,
    );
    final newlyMergedCount =
        (merged.length - pageResult.items.length).clamp(0, merged.length);

    state = PaginatedCircularsState(
      items: merged,
      totalCount: pageResult.totalCount + newlyMergedCount,
      page: 1,
      pageSize: pageResult.pageSize,
      isLoading: false,
    );

    return CircularsRefreshResult(
      totalCount: state.totalCount > 0
          ? state.totalCount
          : refreshResult.totalCount,
      newCirculars: refreshResult.newCirculars,
    );
  }
}

final paginatedCircularsProvider =
    NotifierProvider<PaginatedCircularsNotifier, PaginatedCircularsState>(
  PaginatedCircularsNotifier.new,
);
