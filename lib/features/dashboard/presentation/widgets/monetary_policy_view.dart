import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../ai_summary/presentation/ai_summary_sheet.dart';
import '../../../circulars/models/circular_model.dart';
import '../../../pdf_viewer/presentation/pdf_viewer_screen.dart';
import '../../../saved/presentation/portal_webview_screen.dart';
import '../../models/policy_models.dart';
import '../../providers/dashboard_provider.dart';
import 'policy_dual_insight_sheet.dart';

/// Detailed Monetary Policy (BB) view with cycle switcher, corridor visualizer,
/// 6 target-vs-actual animated gauges, expandable directives, and PDF/AI tools.
class MonetaryPolicyView extends ConsumerStatefulWidget {
  const MonetaryPolicyView({super.key});

  @override
  ConsumerState<MonetaryPolicyView> createState() => _MonetaryPolicyViewState();
}

class _MonetaryPolicyViewState extends ConsumerState<MonetaryPolicyView> {
  final Set<String> _expandedDirectives = {'fx'};

  CircularModel _asMpsCircular(MonetaryPolicyStatement mps) {
    return CircularModel(
      id: 'mps_${mps.cycleKey}',
      circularNumber: 'BB MPS · ${mps.label}',
      department: BbDepartment.brpd,
      title: 'Monetary Policy Statement (${mps.periodMonths})',
      summary:
          'Bangladesh Bank ${mps.label} (${mps.periodMonths}) sets Policy Rate (Repo) at ${mps.repoRate.toStringAsFixed(2)}%, SDF ${mps.sdfRate.toStringAsFixed(2)}%, and SLF ${mps.slfRate.toStringAsFixed(2)}%.',
      keyHighlights: [
        for (final t in mps.targets.take(4))
          '${t.titleEn}: ${t.actual.toStringAsFixed(2)}% vs ${t.target.toStringAsFixed(2)}% target',
      ],
      issueDate: DateTime(2026, 7, 27),
      effectiveDate: DateTime(2026, 7, 27),
      status: CircularStatus.active,
      keywords: const ['MPS', 'Repo', 'CPI', 'CRR', 'SLR'],
      pdfUrl: mps.pdfUrl,
      isMaster: true,
    );
  }

  void _openOfficialMps(MonetaryPolicyStatement mps) {
    final url = mps.pdfUrl;
    if (url != null && url.toLowerCase().contains('.pdf')) {
      pushPdfViewer(context, _asMpsCircular(mps));
    } else {
      pushPortalWebView(
        context,
        title: 'BB MPS (${mps.label})',
        url: url ?? 'https://www.bb.org.bd/en/index.php/monetarypolicy/mps',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final amber = AppColors.warning(brightness);

    final statements = ref.watch(monetaryPoliciesProvider);
    final selectedKey = ref.watch(selectedMpsCycleKeyProvider);
    final lang = ref.watch(policyLanguageProvider);
    final isBn = lang == PolicyLanguage.bangla;

    final mps = statements.firstWhere(
      (s) => s.cycleKey == selectedKey,
      orElse: () => statements.first,
    );

    final ratio = ((mps.callMoneyRate - mps.sdfRate) /
            (mps.slfRate - mps.sdfRate).clamp(0.1, 20.0))
        .clamp(0.03, 0.97);
    final spreadBps = ((mps.callMoneyRate - mps.repoRate) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Period Header + Cycle Switcher + বাংলা/English Toggle
        GlassContainer(
          borderRadius: BorderRadius.circular(20),
          blurSigma: 20,
          padding: const EdgeInsets.all(15),
          backgroundColor:
              isDark ? const Color(0xCC151B20) : const Color(0xEBFFFFFF),
          borderColor: AppColors.border(brightness),
          shadows: const [],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MONETARY POLICY STATEMENT',
                          style: AppTextStyles.categoryTag(brightness).copyWith(
                            color: emerald,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${mps.label} · ${mps.periodMonths}',
                          style: AppTextStyles.headline(brightness).copyWith(
                            fontSize: 16.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Published: ${mps.publishedDate}',
                          style: AppTextStyles.caption(brightness).copyWith(
                            color: AppColors.textSecondary(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    initialValue: mps.cycleKey,
                    onSelected: (key) {
                      AppHaptics.selection();
                      ref.read(selectedMpsCycleKeyProvider.notifier).select(key);
                    },
                    itemBuilder: (_) => [
                      for (final item in statements)
                        PopupMenuItem<String>(
                          value: item.cycleKey,
                          child: Text('${item.label} (${item.periodMonths})'),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.22 : 0.11),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            mps.label,
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            CupertinoIcons.chevron_down,
                            size: 13,
                            color: accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<PolicyLanguage>(
                  groupValue: lang,
                  thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                  backgroundColor: AppColors.neutralFill(brightness),
                  onValueChanged: (next) {
                    if (next == null) return;
                    AppHaptics.selection();
                    ref.read(policyLanguageProvider.notifier).select(next);
                  },
                  children: {
                    for (final l in PolicyLanguage.values)
                      l: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          l.label,
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(brightness),
                          ),
                        ),
                      ),
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 2. Interactive Interest Rate Corridor Visualizer + CRR/SLR/Bank Rate Strip
        BouncingTap(
          onTap: () => showPolicyDualInsightSheet(
            context,
            initialLanguage: lang,
            insight: PolicyDualInsight(
              titleBn: 'নীতি সুদহার ও তারল্য করিডোর',
              titleEn: 'Policy Rate (Repo) & Rate Corridor',
              valueDisplay:
                  'Repo ${mps.repoRate.toStringAsFixed(2)}% · Spread ${mps.corridorSpreadBps} bps',
              badgeLabel: 'BB Monetary Policy',
              citizenBn:
                  'নীতি সুদহার ১০% থাকায় ব্যাংক ঋণের সুদ ও এফডিআর/সঞ্চয়ী সুদের হার উচ্চ পর্যায়ে রয়েছে; মূল্যস্ফীতি কমলে সুদ ধীরে ধীরে কমতে পারে।',
              citizenEn:
                  'With the 10.00% policy rate active, bank loan EMIs and deposit rates stay elevated until inflation cools sustainably.',
              expertBn:
                  'SDF (${mps.sdfRate.toStringAsFixed(2)}%) থেকে SLF (${mps.slfRate.toStringAsFixed(2)}%) করিডোরের ভেতর কল মানি রেট (${mps.callMoneyRate.toStringAsFixed(2)}%) অবস্থান করছে।',
              expertEn:
                  'Overnight Call Money (${mps.callMoneyRate.toStringAsFixed(2)}%) clears ${spreadBps >= 0 ? '+' : ''}$spreadBps bps relative to Repo inside the ${mps.corridorSpreadBps} bps corridor.',
              technicalNote:
                  'CRR ${mps.crrRate.toStringAsFixed(1)}% · SLR ${mps.slrRate.toStringAsFixed(1)}% · Bank Rate ${mps.bankRate.toStringAsFixed(1)}%',
            ),
          ),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border(brightness), width: 0.8),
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
                    Text(
                      'Spread ${mps.corridorSpreadBps} bps',
                      style: AppTextStyles.caption(brightness).copyWith(
                        color: emerald,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.5, end: ratio),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, animRatio, _) {
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final dotX = (w * animRatio).clamp(10.0, w - 10.0);
                        return SizedBox(
                          height: 30,
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              Container(
                                height: 9,
                                width: w,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  gradient: LinearGradient(
                                    colors: [
                                      emerald.withValues(alpha: 0.35),
                                      accent.withValues(alpha: 0.45),
                                      amber.withValues(alpha: 0.38),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: (w * 0.5) - 1,
                                child: Container(
                                  width: 2,
                                  height: 16,
                                  color: AppColors.textPrimary(brightness)
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              Positioned(
                                left: dotX - 8,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: emerald,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    _RatePoint(
                      label: 'SDF (Floor)',
                      value: '${mps.sdfRate.toStringAsFixed(2)}%',
                      color: emerald,
                      align: CrossAxisAlignment.start,
                    ),
                    _RatePoint(
                      label: 'Repo (Policy)',
                      value: '${mps.repoRate.toStringAsFixed(2)}%',
                      color: accent,
                      align: CrossAxisAlignment.center,
                    ),
                    _RatePoint(
                      label: 'SLF (Ceiling)',
                      value: '${mps.slfRate.toStringAsFixed(2)}%',
                      color: amber,
                      align: CrossAxisAlignment.end,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: AppColors.border(brightness)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _ReservePill(
                      label: 'CRR',
                      value: mps.crrRate,
                      brightness: brightness,
                    ),
                    const SizedBox(width: 8),
                    _ReservePill(
                      label: 'SLR',
                      value: mps.slrRate,
                      brightness: brightness,
                    ),
                    const SizedBox(width: 8),
                    _ReservePill(
                      label: 'Bank Rate',
                      value: mps.bankRate,
                      brightness: brightness,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isBn
                      ? 'সাধারণ মানুষ ও ব্যাংকারদের বিশ্লেষণ দেখতে ট্যাপ করুন'
                      : 'Tap for Everyday Citizen & Banker analysis',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 10.5,
                    color: AppColors.textTertiary(brightness),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 3. Macroeconomic Targets vs. Actuals (6 Tappable Animated Gauges)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'MACROECONOMIC TARGETS VS. ACTUALS',
            style: AppTextStyles.categoryTag(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (int i = 0; i < mps.targets.length; i++) ...[
          _TargetComparisonCard(
            target: mps.targets[i],
            lang: lang,
            onTap: () => showPolicyDualInsightSheet(
              context,
              insight: mps.targets[i].toDualInsight(),
              initialLanguage: lang,
            ),
          ),
          if (i < mps.targets.length - 1) const SizedBox(height: 9),
        ],

        const SizedBox(height: 16),

        // 4. Categorized Policy Directives (4 Expandable Accordions)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'CATEGORIZED POLICY DIRECTIVES',
            style: AppTextStyles.categoryTag(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (final dir in mps.directives) ...[
          _DirectiveAccordion(
            directive: dir,
            lang: lang,
            isExpanded: _expandedDirectives.contains(dir.categoryKey),
            onToggle: () {
              AppHaptics.light();
              setState(() {
                if (!_expandedDirectives.add(dir.categoryKey)) {
                  _expandedDirectives.remove(dir.categoryKey);
                }
              });
            },
          ),
          const SizedBox(height: 9),
        ],

        const SizedBox(height: 8),

        // 5. Official MPS PDF & AI Briefing Bar
        Row(
          children: [
            Expanded(
              child: BouncingTap(
                onTap: () => _openOfficialMps(mps),
                borderRadius: BorderRadius.circular(15),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        CupertinoIcons.doc_richtext,
                        size: 16,
                        color: Colors.white,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Official MPS PDF',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BouncingTap(
                onTap: () =>
                    showAiSummarySheet(context, circular: _asMpsCircular(mps)),
                borderRadius: BorderRadius.circular(15),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: emerald.withValues(alpha: isDark ? 0.45 : 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.sparkles, size: 16, color: emerald),
                      const SizedBox(width: 6),
                      Text(
                        'AI Briefing',
                        style: TextStyle(
                          color: emerald,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RatePoint extends StatelessWidget {
  const _RatePoint({
    required this.label,
    required this.value,
    required this.color,
    required this.align,
  });

  final String label;
  final String value;
  final Color color;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Expanded(
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            label,
            style: AppTextStyles.caption(brightness).copyWith(fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.headline(brightness).copyWith(
              fontSize: 14,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservePill extends StatelessWidget {
  const _ReservePill({
    required this.label,
    required this.value,
    required this.brightness,
  });

  final String label;
  final double value;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.secondaryCard(brightness),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.border(brightness), width: 0.6),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: value),
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              builder: (context, animVal, _) => Text(
                '${animVal.toStringAsFixed(1)}%',
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(brightness),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetComparisonCard extends StatelessWidget {
  const _TargetComparisonCard({
    required this.target,
    required this.lang,
    required this.onTap,
  });

  final MonetaryTargetMetric target;
  final PolicyLanguage lang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final isBn = lang == PolicyLanguage.bangla;
    final emerald = AppColors.brandEmerald(brightness);
    final amber = AppColors.warning(brightness);
    final accent = AppColors.accent(brightness);

    final badgeColor = switch (target.status) {
      'above_target' => amber,
      'tightening' => accent,
      _ => emerald,
    };
    final actualRatio = (target.actual / target.maxScale).clamp(0.05, 1.0);
    final targetRatio = (target.target / target.maxScale).clamp(0.05, 0.96);

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border(brightness), width: 0.7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isBn ? target.titleBn : target.titleEn,
                    style: (isBn
                            ? GoogleFonts.notoSansBengali(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(brightness),
                              )
                            : AppTextStyles.subheadline(brightness).copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(brightness),
                              )),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    target.statusLabel(lang),
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: actualRatio),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, animVal, _) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    return SizedBox(
                      height: 10,
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 6,
                            width: w,
                            decoration: BoxDecoration(
                              color: AppColors.neutralFill(brightness),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          Container(
                            height: 6,
                            width: w * animVal,
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          Positioned(
                            left: (w * targetRatio).clamp(4.0, w - 4.0),
                            child: Container(
                              width: 2.2,
                              height: 10,
                              color: AppColors.textPrimary(brightness)
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Text(
                  'Actual ${target.actual.toStringAsFixed(2)}%',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  ' · Target ${target.target.toStringAsFixed(2)}%',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                Text(
                  isBn ? 'বিস্তারিত >' : 'Insight >',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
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

class _DirectiveAccordion extends StatelessWidget {
  const _DirectiveAccordion({
    required this.directive,
    required this.lang,
    required this.isExpanded,
    required this.onToggle,
  });

  final MonetaryDirectiveItem directive;
  final PolicyLanguage lang;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);
    final isBn = lang == PolicyLanguage.bangla;
    final bullets = isBn ? directive.bulletsBn : directive.bulletsEn;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(brightness), width: 0.7),
      ),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isBn ? directive.titleBn : directive.titleEn,
                      style: isBn
                          ? GoogleFonts.notoSansBengali(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(brightness),
                            )
                          : AppTextStyles.headline(brightness).copyWith(
                              fontSize: 14.5,
                            ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 14,
                    color: AppColors.textTertiary(brightness),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isBn ? directive.summaryBn : directive.summaryEn,
                style: isBn
                    ? GoogleFonts.notoSansBengali(
                        fontSize: 12.5,
                        height: 1.45,
                        color: AppColors.textSecondary(brightness),
                      )
                    : AppTextStyles.caption(brightness).copyWith(
                        fontSize: 12.5,
                        height: 1.38,
                      ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: !isExpanded
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          children: [
                            for (final b in bullets)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Container(
                                        width: 5.5,
                                        height: 5.5,
                                        decoration: BoxDecoration(
                                          color: emerald,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        b,
                                        style: isBn
                                            ? GoogleFonts.notoSansBengali(
                                                fontSize: 13,
                                                height: 1.45,
                                                color: AppColors.textPrimary(
                                                  brightness,
                                                ),
                                              )
                                            : AppTextStyles.caption(brightness)
                                                .copyWith(
                                                fontSize: 12.5,
                                                color: AppColors.textPrimary(
                                                  brightness,
                                                ),
                                                height: 1.4,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
