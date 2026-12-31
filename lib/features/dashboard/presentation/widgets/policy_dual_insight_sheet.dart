import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../models/policy_models.dart';

/// Opens a 100% Bangla dual-audience (সাধারণ মানুষ + অর্থনীতিবিদ ও ব্যাংকার)
/// insight bottom sheet for any tapped Monetary or Fiscal policy indicator.
Future<void> showPolicyDualInsightSheet(
  BuildContext context, {
  required PolicyDualInsight insight,
  PolicyLanguage initialLanguage = PolicyLanguage.bangla,
}) {
  AppHaptics.light();
  return showIosModalSheet(
    context: context,
    builder: (_) => _PolicyDualInsightBody(insight: insight),
  );
}

class _PolicyDualInsightBody extends StatelessWidget {
  const _PolicyDualInsightBody({required this.insight});

  final PolicyDualInsight insight;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final i = insight;

    TextStyle bnStyle(
      Color color, {
      double fontSize = 14,
      FontWeight weight = FontWeight.w400,
    }) {
      return GoogleFonts.notoSansBengali(
        fontSize: fontSize,
        height: 1.54,
        fontWeight: weight,
        color: color,
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        i.badgeLabel,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: emerald,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      i.titleBn.isNotEmpty ? i.titleBn : i.titleEn,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 18.5,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i.valueDisplay,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  AppHaptics.light();
                  Navigator.of(context).pop();
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.neutralFill(brightness),
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(32, 32),
                ),
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 16,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Everyday Citizen Card (বাংলা)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: emerald.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: emerald.withValues(alpha: isDark ? 0.34 : 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(CupertinoIcons.person_2_fill, size: 15, color: emerald),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'সাধারণ মানুষের জন্য',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: emerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  i.citizenBn.isNotEmpty ? i.citizenBn : i.citizenEn,
                  style: bnStyle(AppColors.textPrimary(brightness)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Economist & Banker Technical Card (বাংলা)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border(brightness)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(CupertinoIcons.chart_bar_alt_fill, size: 15, color: accent),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'অর্থনীতিবিদ ও ব্যাংকারদের বিশ্লেষণ',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  i.expertBn.isNotEmpty ? i.expertBn : i.expertEn,
                  style: bnStyle(AppColors.textPrimary(brightness)),
                ),
                if (i.technicalNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    i.technicalNote,
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: AppColors.textSecondary(brightness),
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (i.details.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: AppColors.border(brightness)),
                  const SizedBox(height: 10),
                  for (final line in i.details)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              line,
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 12.5,
                                height: 1.45,
                                color: AppColors.textPrimary(brightness),
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
