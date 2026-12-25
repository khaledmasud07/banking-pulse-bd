import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/dashboard_metric.dart';

class _MpsIndicatorSpec {
  const _MpsIndicatorSpec({
    required this.title,
    required this.actual,
    required this.target,
    required this.maxScale,
    required this.higherIsWarning,
    required this.statusNote,
  });

  final String title;
  final double actual;
  final double target;
  final double maxScale;
  final bool higherIsWarning;
  final String statusNote;
}

/// Compact iOS card comparing Actual vs. Bangladesh Bank MPS Targets for
/// Inflation, Private Sector Credit Growth, and Broad Money (M2) Growth.
class MpsTargetActualCard extends StatelessWidget {
  const MpsTargetActualCard({
    super.key,
    required this.metrics,
  });

  final List<DashboardMetric> metrics;

  double _extractInflation() {
    for (final m in metrics) {
      if (m.id == 'inflation_p2p') {
        final parsed = double.tryParse(
          m.value.replaceAll(RegExp(r'[^0-9.]'), ''),
        );
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return 9.92;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final inflation = _extractInflation();

    final rows = <_MpsIndicatorSpec>[
      _MpsIndicatorSpec(
        title: 'Inflation (P2P)',
        actual: inflation,
        target: 6.50,
        maxScale: 13.0,
        higherIsWarning: true,
        statusNote: 'Above MPS ceiling',
      ),
      const _MpsIndicatorSpec(
        title: 'Private Sector Credit Growth',
        actual: 9.80,
        target: 10.00,
        maxScale: 14.0,
        higherIsWarning: false,
        statusNote: 'Within MPS ceiling',
      ),
      const _MpsIndicatorSpec(
        title: 'Broad Money (M2) Growth',
        actual: 8.40,
        target: 9.50,
        maxScale: 14.0,
        higherIsWarning: false,
        statusNote: 'Aligned with stance',
      ),
    ];

    return BouncingTap(
      onTap: () => showIosToast(
        context,
        message: 'FY27 H1 Monetary Policy Statement benchmark tracking',
      ),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF111C18), Color(0xFF161618)]
                : const [Color(0xFFFFFFFF), Color(0xFFFAFCFB)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'MPS TARGET VS. ACTUAL',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: AppColors.brandEmerald(brightness),
                  ),
                ),
                const Spacer(),
                Text(
                  'BB Monetary Policy',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (int i = 0; i < rows.length; i++) ...[
              _MpsProgressRow(spec: rows[i]),
              if (i < rows.length - 1) const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _MpsProgressRow extends StatelessWidget {
  const _MpsProgressRow({required this.spec});

  final _MpsIndicatorSpec spec;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isOffTrack =
        spec.higherIsWarning ? spec.actual > spec.target : spec.actual > spec.target + 0.5;
    final barColor = isOffTrack
        ? AppColors.warning(brightness)
        : AppColors.brandEmerald(brightness);

    final actualRatio = (spec.actual / spec.maxScale).clamp(0.05, 1.0);
    final targetRatio = (spec.target / spec.maxScale).clamp(0.05, 0.98);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                spec.title,
                style: AppTextStyles.subheadline(brightness).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(brightness),
                ),
              ),
            ),
            Text(
              '${spec.actual.toStringAsFixed(2)}%',
              style: AppTextStyles.subheadline(brightness).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: barColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              ' / ${spec.target.toStringAsFixed(2)}% target',
              style: AppTextStyles.caption(brightness).copyWith(
                fontSize: 11.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: actualRatio),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: 12,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 8,
                        width: width,
                        decoration: BoxDecoration(
                          color: AppColors.neutralFill(brightness),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Container(
                        height: 8,
                        width: width * value,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Positioned(
                        left: (width * targetRatio).clamp(2.0, width - 4.0),
                        child: Container(
                          width: 2.5,
                          height: 12,
                          decoration: BoxDecoration(
                            color: AppColors.textPrimary(brightness)
                                .withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
