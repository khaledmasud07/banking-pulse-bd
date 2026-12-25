import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/dashboard_metric.dart';

/// Visualizes Bangladesh Bank's Monetary Policy Interest Rate Corridor:
/// SDF (Floor) — Repo (Policy Rate) — SLF (Ceiling) with a glowing animated
/// marker showing where today's Call Money Rate trades inside the corridor.
class InterestRateCorridorCard extends StatelessWidget {
  const InterestRateCorridorCard({
    super.key,
    required this.metrics,
  });

  final List<DashboardMetric> metrics;

  double _extractPercent(String id, double fallback) {
    for (final m in metrics) {
      if (m.id == id) {
        final parsed = double.tryParse(
          m.value.replaceAll(RegExp(r'[^0-9.]'), ''),
        );
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final amber = AppColors.warning(brightness);

    final repo = _extractPercent('policy_rate_repo', 10.00);
    final callMoney = _extractPercent('call_money_rate', 9.85);
    final sdf = repo - 1.50; // Standing Deposit Facility (Floor: -150 bps)
    final slf = repo + 1.50; // Standing Lending Facility (Ceiling: +150 bps)

    final ratio = ((callMoney - sdf) / (slf - sdf)).clamp(0.02, 0.98);
    final spreadBps = ((callMoney - repo) * 100).round();
    final spreadLabel = spreadBps == 0
        ? 'At Repo'
        : '${spreadBps > 0 ? '+' : ''}$spreadBps bps vs Repo';

    return BouncingTap(
      onTap: () => showIosToast(
        context,
        message:
            'Corridor: SDF ${sdf.toStringAsFixed(2)}% · Repo ${repo.toStringAsFixed(2)}% · SLF ${slf.toStringAsFixed(2)}%',
      ),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF131A22), Color(0xFF161618)]
                : const [Color(0xFFFFFFFF), Color(0xFFFAFBFD)],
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
                  'INTEREST RATE CORRIDOR',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: accent,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Call Money ${callMoney.toStringAsFixed(2)}% · $spreadLabel',
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: emerald,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Corridor Bar with SDF Floor, Repo Center, SLF Ceiling, & Call Money dot
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.5, end: ratio),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, animRatio, _) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final barWidth = constraints.maxWidth;
                    final dotX = (barWidth * animRatio).clamp(10.0, barWidth - 10.0);
                    final centerX = barWidth * 0.5;

                    return SizedBox(
                      height: 34,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 10,
                            width: barWidth,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: [
                                  emerald.withValues(alpha: isDark ? 0.45 : 0.30),
                                  accent.withValues(alpha: isDark ? 0.55 : 0.38),
                                  amber.withValues(alpha: isDark ? 0.48 : 0.32),
                                ],
                              ),
                            ),
                          ),
                          // Repo midpoint tick
                          Positioned(
                            left: centerX - 1,
                            child: Container(
                              width: 2,
                              height: 18,
                              decoration: BoxDecoration(
                                color: AppColors.textPrimary(brightness)
                                    .withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          // Glowing Call Money marker dot
                          Positioned(
                            left: dotX - 9,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: emerald,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: emerald.withValues(alpha: 0.60),
                                    blurRadius: 10,
                                    spreadRadius: 1,
                                  ),
                                ],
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
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _CorridorBoundLabel(
                    label: 'SDF (Floor)',
                    value: '${sdf.toStringAsFixed(2)}%',
                    align: CrossAxisAlignment.start,
                    color: emerald,
                  ),
                ),
                Expanded(
                  child: _CorridorBoundLabel(
                    label: 'Repo (Policy)',
                    value: '${repo.toStringAsFixed(2)}%',
                    align: CrossAxisAlignment.center,
                    color: accent,
                  ),
                ),
                Expanded(
                  child: _CorridorBoundLabel(
                    label: 'SLF (Ceiling)',
                    value: '${slf.toStringAsFixed(2)}%',
                    align: CrossAxisAlignment.end,
                    color: amber,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CorridorBoundLabel extends StatelessWidget {
  const _CorridorBoundLabel({
    required this.label,
    required this.value,
    required this.align,
    required this.color,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          style: AppTextStyles.caption(brightness).copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.subheadline(brightness).copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
