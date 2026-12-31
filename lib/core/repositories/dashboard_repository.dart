import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/dashboard/data/mock_dashboard_data.dart';
import '../../features/dashboard/models/dashboard_metric.dart';
import '../services/supabase_config.dart';

/// Fetches Bangladesh Bank macro dashboard metrics and 6-month history from
/// Supabase, automatically falling back to `MockDashboardData.metrics`.
class DashboardRepository {
  DashboardRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.clientOrNull;

  Future<List<DashboardMetric>> fetchMetrics() async {
    final client = _client;
    if (client == null) return MockDashboardData.metrics;

    try {
      final rows = await client
          .from('dashboard_metrics')
          .select('*, dashboard_metric_history(recorded_date, value)')
          .order('display_order', ascending: true);

      if (rows.isEmpty) return MockDashboardData.metrics;

      final mapped = rows
          .map((row) => _mapMetricRow(Map<String, dynamic>.from(row)))
          .where((m) => m.id != 'tbill_91d_yield')
          .toList(growable: false);
      if (mapped.isEmpty) return MockDashboardData.metrics;
      return mapped;
    } catch (_) {
      return MockDashboardData.metrics;
    }
  }

  DashboardMetric _mapMetricRow(Map<String, dynamic> row) {
    final key = row['metric_key'] as String? ?? '';
    final mockTemplate = _findMockByKey(key);

    final category = key == 'inflation_p2p'
        ? DashboardSection.monetaryRates
        : switch (row['category'] as String?) {
            'forex_external' => DashboardSection.forexExternal,
            'sector_macro' => DashboardSection.sectorHealth,
            _ => DashboardSection.monetaryRates,
          };

    final direction = switch (row['delta_direction'] as String?) {
      'up' => DeltaDirection.up,
      'down' => DeltaDirection.down,
      _ => DeltaDirection.flat,
    };

    final historyRows = (row['dashboard_metric_history'] as List<dynamic>? ??
            const [])
        .whereType<Map<String, dynamic>>()
        .toList()
      ..sort(
        (a, b) => (a['recorded_date'] as String)
            .compareTo(b['recorded_date'] as String),
      );

    final sixMonthHistory = historyRows.isNotEmpty
        ? historyRows.map((h) {
            final dt = DateTime.tryParse(h['recorded_date'] as String? ?? '');
            final label = dt != null
                ? _shortMonth(dt.month)
                : (h['recorded_date'] as String? ?? '');
            return MonthlyDataPoint(
              label: label,
              value: (h['value'] as num?)?.toDouble() ?? 0,
            );
          }).toList(growable: false)
        : (mockTemplate?.sixMonthHistory ?? const []);

    final sparkline = sixMonthHistory.length >= 2
        ? sixMonthHistory.map((p) => p.value).toList(growable: false)
        : (mockTemplate?.sparklinePoints ?? const []);

    final rawDelta = row['delta_display'] as String? ?? '0.00%';
    final deltaDisplay = (key == 'inflation_p2p' &&
            !rawDelta.toLowerCase().contains('yoy') &&
            !rawDelta.toLowerCase().contains('mom'))
        ? '$rawDelta YoY'
        : rawDelta;

    return DashboardMetric(
      id: key.isNotEmpty ? key : (row['id'] as String? ?? ''),
      section: category,
      title: row['title'] as String? ?? mockTemplate?.title ?? '',
      shortTitle: mockTemplate?.shortTitle ?? (row['title'] as String? ?? ''),
      categoryTag: mockTemplate?.categoryTag ?? category.title.toUpperCase(),
      value: row['display_value'] as String? ?? mockTemplate?.value ?? '—',
      deltaText: deltaDisplay,
      deltaDirection: direction,
      deltaSentiment: mockTemplate?.deltaSentiment ??
          (direction == DeltaDirection.up
              ? DeltaSentiment.positive
              : (direction == DeltaDirection.down
                  ? DeltaSentiment.negative
                  : DeltaSentiment.neutral)),
      lastUpdated: row['last_updated_label'] as String? ?? 'Today',
      sparklinePoints: sparkline,
      sixMonthHistory: sixMonthHistory,
      bankerInsight:
          row['description'] as String? ?? mockTemplate?.bankerInsight ?? '',
      source: mockTemplate?.source ?? 'Bangladesh Bank',
      valuePrefix: mockTemplate?.valuePrefix ?? '',
      valueSuffix: mockTemplate?.valueSuffix ?? '',
      decimals: mockTemplate?.decimals ?? 2,
      accentIcon: mockTemplate?.accentIcon ?? CupertinoIcons.chart_bar,
      isWide: mockTemplate?.isWide ?? false,
    );
  }

  DashboardMetric? _findMockByKey(String key) {
    for (final m in MockDashboardData.metrics) {
      if (m.id == key) return m;
    }
    return null;
  }

  static String _shortMonth(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (month < 1 || month > 12) return '';
    return names[month - 1];
  }
}
