import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';

/// Clean 2-column Bento snapshot card displaying Sector Excess Liquidity,
/// Advance-Deposit Ratio (ADR) vs. BB limit, and SME / Agri Disbursement progress.
class SectorLiquidityCard extends StatelessWidget {
  const SectorLiquidityCard({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    const double adrActual = 81.4;
    const double adrLimit = 87.0;
    const double smeDisbursementProgress = 0.76;

    return BouncingTap(
      onTap: () => showIosToast(
        context,
        message: 'ADR $adrActual% (BB ceiling $adrLimit%) · Excess Liquidity ৳1.82L Cr',
      ),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF141624), Color(0xFF161618)]
                : const [Color(0xFFFFFFFF), Color(0xFFFAFAFD)],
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
                  'SECTOR LIQUIDITY & ADR SNAPSHOT',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: AppColors.systemIndigoLight,
                  ),
                ),
                const Spacer(),
                Icon(
                  CupertinoIcons.chart_bar_alt_fill,
                  size: 15,
                  color: AppColors.textTertiary(brightness),
                ),
              ],
            ),
            const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryCard(brightness),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Excess Liquidity',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '৳1.82L Cr',
                            style: AppTextStyles.title2(brightness).copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '+4.2% MoM · Treasury T-Bills',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 10.5,
                              color: emerald,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryCard(brightness),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Advance-Deposit (ADR)',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${adrActual.toStringAsFixed(1)}%',
                                style: AppTextStyles.title2(brightness).copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '/ ${adrLimit.toStringAsFixed(0)}%',
                                style: AppTextStyles.caption(brightness).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0,
                              end: (adrActual / 100.0).clamp(0.0, 1.0),
                            ),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: v,
                                  minHeight: 6,
                                  backgroundColor:
                                      AppColors.neutralFill(brightness),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    accent,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'SME & Agri Disbursement (FY Target)',
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                Text(
                  '76% Achieved',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontWeight: FontWeight.w800,
                    color: emerald,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: smeDisbursementProgress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 7,
                    backgroundColor: AppColors.neutralFill(brightness),
                    valueColor: AlwaysStoppedAnimation<Color>(emerald),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
