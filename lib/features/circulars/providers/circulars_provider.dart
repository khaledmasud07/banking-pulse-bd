import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../data/mock_circulars_data.dart';
import '../models/circular_model.dart';

/// Holds live Supabase circulars when configured, starting immediately with
/// `MockCircularsData.circulars` so UI renders without blocking or flickering.
class CircularsDataNotifier extends Notifier<List<CircularModel>> {
  @override
  List<CircularModel> build() {
    Future.microtask(refresh);
    return MockCircularsData.circulars;
  }

  Future<void> refresh() async {
    final repo = ref.read(circularsRepositoryProvider);
    final items = await repo.fetchCirculars();
    state = items;
  }
}

final circularsDataProvider =
    NotifierProvider<CircularsDataNotifier, List<CircularModel>>(
  CircularsDataNotifier.new,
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
