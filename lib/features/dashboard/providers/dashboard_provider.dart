import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../../../core/services/dashboard_ticker_service.dart';
import '../../circulars/providers/circulars_provider.dart';
import '../../news/providers/news_provider.dart';
import '../data/mock_dashboard_data.dart';
import '../data/mock_policy_data.dart';
import '../models/dashboard_metric.dart';
import '../models/policy_models.dart';

/// 3 equal-width 2-line primary Dashboard views (Option 1).
enum DashboardSegment {
  marketPulse('Market\nPulse'),
  monetaryFiscal('Monetary\n& Fiscal'),
  policySector('Policy &\nSector');

  const DashboardSegment(this.label);

  final String label;
}

/// Inner pill switcher inside Monetary & Fiscal view.
enum MonetaryFiscalSubTab {
  monetary('Monetary Policy (BB)'),
  fiscal('Fiscal Policy (MoF)');

  const MonetaryFiscalSubTab(this.label);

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

class MonetaryFiscalSubTabNotifier extends Notifier<MonetaryFiscalSubTab> {
  @override
  MonetaryFiscalSubTab build() => MonetaryFiscalSubTab.monetary;

  void select(MonetaryFiscalSubTab tab) => state = tab;
}

final monetaryFiscalSubTabProvider =
    NotifierProvider<MonetaryFiscalSubTabNotifier, MonetaryFiscalSubTab>(
  MonetaryFiscalSubTabNotifier.new,
);

/// Global language toggle for Monetary & Fiscal policy insights (default Bangla).
class PolicyLanguageNotifier extends Notifier<PolicyLanguage> {
  @override
  PolicyLanguage build() => PolicyLanguage.bangla;

  void select(PolicyLanguage lang) => state = lang;
}

final policyLanguageProvider =
    NotifierProvider<PolicyLanguageNotifier, PolicyLanguage>(
  PolicyLanguageNotifier.new,
);

class SelectedMpsCycleNotifier extends Notifier<String> {
  @override
  String build() => MockPolicyData.monetaryStatements.first.cycleKey;

  void select(String key) => state = key;
}

final selectedMpsCycleKeyProvider =
    NotifierProvider<SelectedMpsCycleNotifier, String>(
  SelectedMpsCycleNotifier.new,
);

class SelectedFiscalYearNotifier extends Notifier<String> {
  @override
  String build() => MockPolicyData.fiscalBudgets.first.fyKey;

  void select(String key) => state = key;
}

final selectedFiscalYearKeyProvider =
    NotifierProvider<SelectedFiscalYearNotifier, String>(
  SelectedFiscalYearNotifier.new,
);

class MonetaryPoliciesNotifier extends Notifier<List<MonetaryPolicyStatement>> {
  @override
  List<MonetaryPolicyStatement> build() {
    Future.microtask(refresh);
    return MockPolicyData.monetaryStatements;
  }

  Future<void> refresh() async {
    final repo = ref.read(policyRepositoryProvider);
    final items = await repo.fetchMonetaryStatements();
    if (items.isNotEmpty) {
      state = items;
    }
  }
}

final monetaryPoliciesProvider =
    NotifierProvider<MonetaryPoliciesNotifier, List<MonetaryPolicyStatement>>(
  MonetaryPoliciesNotifier.new,
);

class FiscalBudgetsNotifier extends Notifier<List<FiscalPolicyBudget>> {
  @override
  List<FiscalPolicyBudget> build() {
    Future.microtask(refresh);
    return MockPolicyData.fiscalBudgets;
  }

  Future<void> refresh() async {
    final repo = ref.read(policyRepositoryProvider);
    final items = await repo.fetchFiscalBudgets();
    if (items.isNotEmpty) {
      state = items;
    }
  }
}

final fiscalBudgetsProvider =
    NotifierProvider<FiscalBudgetsNotifier, List<FiscalPolicyBudget>>(
  FiscalBudgetsNotifier.new,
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
