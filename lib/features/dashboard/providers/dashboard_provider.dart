import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../../../core/services/dashboard_ticker_service.dart';
import '../../circulars/providers/circulars_provider.dart';
import '../../news/providers/news_provider.dart';
import '../data/mock_dashboard_data.dart';
import '../models/dashboard_metric.dart';

enum DashboardSegment {
  marketPulse('Market Pulse'),
  policySector('Policy & Sector');

  const DashboardSegment(this.label);

  final String label;
}

class DashboardSegmentNotifier extends Notifier<DashboardSegment> {
  @override
  DashboardSegment build() => DashboardSegment.marketPulse;

  void select(DashboardSegment segment) => state = segment;
}

final dashboardSegmentProvider =
    NotifierProvider<DashboardSegmentNotifier, DashboardSegment>(
  DashboardSegmentNotifier.new,
);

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

/// Manages shuffled AI/fallback ticker highlights cached across launches and
/// re-shuffled on every launch and pull-to-refresh.
class DashboardTickerNotifier extends Notifier<List<String>> {
  final DashboardTickerService _service = DashboardTickerService();

  @override
  List<String> build() {
    final metrics = MockDashboardData.metrics;
    final circulars = ref.read(circularsDataProvider);
    final news = ref.read(newsArticlesProvider);
    Future.microtask(() => refresh(forceRefresh: false));
    return DashboardTickerService.buildFallbackHighlights(
      metrics: metrics,
      circulars: circulars,
      news: news,
    );
  }

  Future<void> refresh({bool forceRefresh = false}) async {
    final metrics = ref.read(dashboardMetricsProvider);
    final circulars = ref.read(circularsDataProvider);
    final news = ref.read(newsArticlesProvider);
    final highlights = await _service.getHighlights(
      metrics: metrics,
      circulars: circulars,
      news: news,
      forceRefresh: forceRefresh,
    );
    state = highlights;
  }
}

final dashboardTickerProvider =
    NotifierProvider<DashboardTickerNotifier, List<String>>(
  DashboardTickerNotifier.new,
);
