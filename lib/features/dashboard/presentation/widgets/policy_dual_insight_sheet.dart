import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../models/policy_models.dart';

/// Opens a dual-audience (Everyday Citizen + Economist/Banker) insight sheet
/// with an inline `বাংলা | English` switcher (default `বাংলা`).
Future<void> showPolicyDualInsightSheet(
  BuildContext context, {
  required PolicyDualInsight insight,
  PolicyLanguage initialLanguage = PolicyLanguage.bangla,
}) {
  AppHaptics.light();
  return showIosModalSheet(
    context: context,
    builder: (_) => _PolicyDualInsightBody(
      insight: insight,
      initialLanguage: initialLanguage,
    ),
  );
}

class _PolicyDualInsightBody extends StatefulWidget {
  const _PolicyDualInsightBody({
    required this.insight,
    required this.initialLanguage,
  });

  final PolicyDualInsight insight;
  final PolicyLanguage initialLanguage;

  @override
  State<_PolicyDualInsightBody> createState() => _PolicyDualInsightBodyState();
}

class _PolicyDualInsightBodyState extends State<_PolicyDualInsightBody> {
  late PolicyLanguage _lang = widget.initialLanguage;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final isBn = _lang == PolicyLanguage.bangla;
    final i = widget.insight;

    TextStyle bodyStyle(Color color, {double fontSize = 14, FontWeight weight = FontWeight.w400}) {
      if (isBn) {
        return GoogleFonts.notoSansBengali(
          fontSize: fontSize,
          height: 1.56,
          fontWeight: weight,
          color: color,
        );
      }
      return AppTextStyles.body(brightness).copyWith(
        fontSize: fontSize,
        height: 1.48,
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
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        i.badgeLabel.toUpperCase(),
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          fontSize: 9.5,
                          color: emerald,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isBn && i.titleBn.isNotEmpty ? i.titleBn : i.titleEn,
                      style: isBn
                          ? GoogleFonts.notoSansBengali(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(brightness),
                            )
                          : AppTextStyles.title2(brightness),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i.valueDisplay,
                      style: AppTextStyles.headline(brightness).copyWith(
                        color: accent,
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

          const SizedBox(height: 14),

          // Language Switcher: বাংলা | English
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<PolicyLanguage>(
              groupValue: _lang,
              thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
              backgroundColor: AppColors.neutralFill(brightness),
              onValueChanged: (v) {
                if (v == null) return;
                AppHaptics.selection();
                setState(() => _lang = v);
              },
              children: {
                for (final lang in PolicyLanguage.values)
                  lang: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      lang.label,
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
              },
            ),
          ),

          const SizedBox(height: 16),

          // Everyday Citizen Card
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
                        isBn
                            ? 'সাধারণ মানুষের জন্য (Everyday Impact)'
                            : 'For Everyday Citizens',
                        style: isBn
                            ? GoogleFonts.notoSansBengali(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: emerald,
                              )
                            : AppTextStyles.categoryTag(brightness)
                                .copyWith(color: emerald),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isBn ? i.citizenBn : i.citizenEn,
                  style: bodyStyle(AppColors.textPrimary(brightness)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Economist & Banker Technical Card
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
                        isBn
                            ? 'অর্থনীতিবিদ ও ব্যাংকারদের বিশ্লেষণ'
                            : 'Economist & Banker View',
                        style: isBn
                            ? GoogleFonts.notoSansBengali(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              )
                            : AppTextStyles.categoryTag(brightness)
                                .copyWith(color: accent),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isBn ? i.expertBn : i.expertEn,
                  style: bodyStyle(AppColors.textPrimary(brightness)),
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
                              style: AppTextStyles.caption(brightness).copyWith(
                                color: AppColors.textPrimary(brightness),
                                fontSize: 12,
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
