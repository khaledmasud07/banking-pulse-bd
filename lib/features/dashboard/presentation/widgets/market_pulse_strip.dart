import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../models/dashboard_metric.dart';

/// Horizontally scrollable iOS ticker pill strip displaying daily market movers.
class MarketPulseStrip extends StatelessWidget {
  const MarketPulseStrip({
    super.key,
    required this.metrics,
    required this.onSelectMetric,
  });

  final List<DashboardMetric> metrics;
  final ValueChanged<DashboardMetric> onSelectMetric;

  static const List<String> _tickerIds = [
    'call_money_rate',
    'tbill_91d_yield',
    'inflation_p2p',
    'monthly_remittance',
    'npl_ratio',
  ];

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final tickerMetrics = <DashboardMetric>[];
    for (final id in _tickerIds) {
      for (final m in metrics) {
        if (m.id == id) {
          tickerMetrics.add(m);
          break;
        }
      }
    }
    if (tickerMetrics.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: tickerMetrics.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final m = tickerMetrics[index];
          final arrow = switch (m.deltaDirection) {
            DeltaDirection.up => '↑',
            DeltaDirection.down => '↓',
            DeltaDirection.flat => '•',
          };
          final tint = switch (m.deltaSentiment) {
            DeltaSentiment.positive => AppColors.positive(brightness),
            DeltaSentiment.negative => AppColors.negative(brightness),
            DeltaSentiment.neutral => AppColors.textSecondary(brightness),
          };

          return BouncingTap(
            onTap: () => onSelectMetric(m),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.card(brightness),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: tint.withValues(alpha: isDark ? 0.34 : 0.22),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${m.shortTitle} ${m.value}',
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    arrow,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: tint,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
