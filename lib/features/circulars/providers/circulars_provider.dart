import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/notification_preferences_provider.dart';
import '../../../core/providers/repositories_provider.dart';
import '../../../core/services/circular_notification_service.dart';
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

  /// Re-fetches fresh circulars from repository (bypassing in-memory state).
  Future<CircularsRefreshResult> refresh() async {
    final previousIds = state.map((c) => c.id).toSet();
    final repo = ref.read(circularsRepositoryProvider);
    final items = await repo.fetchCirculars();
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
