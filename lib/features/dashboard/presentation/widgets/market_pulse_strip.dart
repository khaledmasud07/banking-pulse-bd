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
    'inflation_p2p',
    'monthly_remittance',
    'npl_ratio',
    'forex_reserve_bpm6',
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

    Widget buildMover(DashboardMetric m) {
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
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 39,
          constraints: const BoxConstraints(minWidth: 152),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: AppColors.card(brightness),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: tint.withValues(alpha: isDark ? 0.30 : 0.20),
              width: 0.7,
            ),
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${m.shortTitle} ${m.value}',
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(brightness),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 5),
              Text(
                arrow,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: tint,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final firstRow = tickerMetrics.take(3).toList(growable: false);
    final secondRow = tickerMetrics.skip(3).take(2).toList(growable: false);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (int i = 0; i < firstRow.length; i++) ...[
                buildMover(firstRow[i]),
                if (i < firstRow.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
          if (secondRow.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (int i = 0; i < secondRow.length; i++) ...[
                  buildMover(secondRow[i]),
                  if (i < secondRow.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
