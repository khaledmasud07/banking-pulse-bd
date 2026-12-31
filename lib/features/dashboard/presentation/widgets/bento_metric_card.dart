import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../models/dashboard_metric.dart';
import 'delta_badge.dart';
import 'sparkline_chart.dart';

/// iOS Bento Grid card displaying a single Bangladesh Bank macro indicator.
class BentoMetricCard extends StatelessWidget {
  const BentoMetricCard({
    super.key,
    required this.metric,
    required this.onTap,
  });

  final DashboardMetric metric;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final (sentimentFg, _) =
        resolveSentimentColors(brightness, metric.deltaSentiment);
    final sparkColor = metric.deltaSentiment == DeltaSentiment.neutral
        ? AppColors.accent(brightness)
        : sentimentFg;
    final categoryTint = switch (metric.section) {
      DashboardSection.monetaryRates => AppColors.brandEmerald(brightness),
      DashboardSection.forexExternal => AppColors.accent(brightness),
      DashboardSection.sectorHealth => isDark
          ? AppColors.systemIndigoDark
          : AppColors.systemIndigoLight,
    };

    final cardDecoration = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Color.alphaBlend(
                  categoryTint.withValues(alpha: 0.14),
                  const Color(0xFF14181E),
                ),
                const Color(0xFF161618),
              ]
            : [
                Color.alphaBlend(
                  categoryTint.withValues(alpha: 0.045),
                  const Color(0xFFFFFFFF),
                ),
                const Color(0xFFFAFAFC),
              ],
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.05),
        width: 0.6,
      ),
    );

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: cardDecoration,
        padding: EdgeInsets.symmetric(
          horizontal: metric.isWide ? 16 : 14,
          vertical: metric.isWide ? 14 : 12,
        ),
        child: metric.isWide
            ? _WideCardContent(metric: metric, sparkColor: sparkColor)
            : _CompactCardContent(metric: metric, sparkColor: sparkColor),
      ),
    );
  }
}

class _WideCardContent extends StatelessWidget {
  const _WideCardContent({
    required this.metric,
    required this.sparkColor,
  });

  final DashboardMetric metric;
  final Color sparkColor;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top row: category tag + icon + Last Updated badge
        Row(
          children: [
            Icon(
              metric.accentIcon,
              size: 14,
              color: sparkColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                metric.categoryTag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.categoryTag(brightness).copyWith(
                  color: sparkColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            UpdatedBadge(label: metric.lastUpdated),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      metric.value,
                      style: AppTextStyles.metricHero(brightness, large: true)
                          .copyWith(fontSize: 23),
                    ),
                  ),
                  const SizedBox(height: 5),
                  DeltaBadge(
                    deltaText: metric.deltaText,
                    direction: metric.deltaDirection,
                    sentiment: metric.deltaSentiment,
                    compact: true,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: SparklineChart(
                  points: metric.sparklinePoints,
                  lineColor: sparkColor,
                  height: 38,
                  strokeWidth: 1.9,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CompactCardContent extends StatelessWidget {
  const _CompactCardContent({
    required this.metric,
    required this.sparkColor,
  });

  final DashboardMetric metric;
  final Color sparkColor;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top row: category tag + updated badge
        Row(
          children: [
            Expanded(
              child: Text(
                metric.categoryTag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.categoryTag(brightness).copyWith(
                  color: sparkColor,
                ),
              ),
            ),
            const SizedBox(width: 4),
            UpdatedBadge(label: metric.lastUpdated),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          metric.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.subheadline(brightness).copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary(brightness),
            fontSize: 12,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            metric.value,
            style: AppTextStyles.metricHero(brightness).copyWith(
              fontSize: 18,
            ),
          ),
        ),
        const SizedBox(height: 5),
        SparklineChart(
          points: metric.sparklinePoints,
          lineColor: sparkColor,
          height: 26,
          strokeWidth: 1.8,
        ),
        const SizedBox(height: 6),
        DeltaBadge(
          deltaText: metric.deltaText,
          direction: metric.deltaDirection,
          sentiment: metric.deltaSentiment,
          compact: true,
        ),
      ],
    );
  }
}
