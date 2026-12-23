import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/mock_dashboard_data.dart';

/// Compact executive snapshot banner inspired by Apple Stocks / Health cards.
class MacroSummaryBanner extends StatelessWidget {
  const MacroSummaryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF13261F),
                  const Color(0xFF1C1C1E),
                ]
              : [
                  const Color(0xFFE9F5F0),
                  const Color(0xFFFFFFFF),
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: emerald.withValues(alpha: isDark ? 0.30 : 0.22),
          width: 1,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: emerald.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                  spreadRadius: -6,
                ),
              ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: emerald.withValues(alpha: isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              CupertinoIcons.chart_bar_alt_fill,
              size: 18,
              color: emerald,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: emerald,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'BANGLADESH BANK · MARKET BRIEF',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          color: emerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  MockDashboardData.macroStatusSummary,
                  style: AppTextStyles.callout(brightness).copyWith(
                    color: AppColors.textPrimary(brightness),
                    height: 1.38,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  MockDashboardData.snapshotTimestamp,
                  style: AppTextStyles.caption(brightness),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
