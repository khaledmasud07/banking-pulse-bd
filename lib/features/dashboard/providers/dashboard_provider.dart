import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../data/mock_dashboard_data.dart';
import '../models/dashboard_metric.dart';

/// Holds live Supabase dashboard metrics when configured, starting immediately
/// with `MockDashboardData.metrics` for instant offline-first rendering.
class DashboardMetricsNotifier extends Notifier<List<DashboardMetric>> {
  @override
  List<DashboardMetric> build() {
    Future.microtask(refresh);
    return MockDashboardData.metrics;
  }

  Future<void> refresh() async {
    final repo = ref.read(dashboardRepositoryProvider);
    final metrics = await repo.fetchMetrics();
    state = metrics;
  }
}

final dashboardMetricsProvider =
    NotifierProvider<DashboardMetricsNotifier, List<DashboardMetric>>(
  DashboardMetricsNotifier.new,
);
