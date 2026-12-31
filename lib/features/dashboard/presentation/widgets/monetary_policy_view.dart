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

/// 100% Bangla Monetary Policy (BB) view with cycle switcher, corridor
/// visualizer, 6 target-vs-actual gauges, expandable directives, and PDF/AI.
class MonetaryPolicyView extends ConsumerStatefulWidget {
  const MonetaryPolicyView({super.key});

  @override
  ConsumerState<MonetaryPolicyView> createState() => _MonetaryPolicyViewState();
}

class _MonetaryPolicyViewState extends ConsumerState<MonetaryPolicyView> {
  final Set<String> _expandedDirectives = {'fx'};

  String _bnCycleMonths(MonetaryPolicyStatement mps) {
    final lower = mps.periodMonths.toLowerCase();
    if (lower.contains('jul') && lower.contains('2026')) {
      return 'জুলাই–ডিসেম্বর ২০২৬';
    }
    if (lower.contains('jan') && lower.contains('2026')) {
      return 'জানুয়ারি–জুন ২০২৬';
    }
    if (lower.contains('jul') && lower.contains('2025')) {
      return 'জুলাই–ডিসেম্বর ২০২৫';
    }
    return mps.periodMonths;
  }

  CircularModel _asMpsCircular(MonetaryPolicyStatement mps) {
    return CircularModel(
      id: 'mps_${mps.cycleKey}_v2',
      circularNumber: 'বাংলাদেশ ব্যাংক MPS · ${mps.label}',
      department: BbDepartment.brpd,
      title: 'মুদ্রানীতি বিবৃতি (MPS) — ${_bnCycleMonths(mps)}',
      summary:
          'বাংলাদেশ ব্যাংকের ${mps.label} মুদ্রানীতিতে নীতি সুদহার (Repo) ${mps.repoRate.toStringAsFixed(2)}%, SDF ${mps.sdfRate.toStringAsFixed(2)}% এবং SLF ${mps.slfRate.toStringAsFixed(2)}% নির্ধারণ করা হয়েছে।',
      keyHighlights: [
        for (final t in mps.targets.take(4))
          '${t.titleBn}: অর্জন ${t.actual.toStringAsFixed(2)}% (লক্ষ্য ${t.target.toStringAsFixed(2)}%)',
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
        title: 'বাংলাদেশ ব্যাংক MPS (${mps.label})',
        url: url ??
            'https://www.bb.org.bd/en/index.php/monetaryactivity/monetarypolicy',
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
        // 1. Period Header + Cycle Switcher (100% বাংলা)
        GlassContainer(
          borderRadius: BorderRadius.circular(20),
          blurSigma: 20,
          padding: const EdgeInsets.all(15),
          backgroundColor:
              isDark ? const Color(0xCC151B20) : const Color(0xEBFFFFFF),
          borderColor: AppColors.border(brightness),
          shadows: const [],
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'বাংলাদেশ ব্যাংক মুদ্রানীতি (MPS)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${mps.label} · ${_bnCycleMonths(mps)}',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 16.5,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'প্রকাশের তারিখ: ${mps.publishedDate} · সংকোচনমূলক ও স্থিতিশীল অবস্থান',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11.5,
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
                      child: Text('${item.label} (${_bnCycleMonths(item)})'),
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
        ),

        const SizedBox(height: 12),

        // 2. Interactive Interest Rate Corridor Visualizer + CRR/SLR/Bank Rate Strip
        BouncingTap(
          onTap: () => showPolicyDualInsightSheet(
            context,
            insight: PolicyDualInsight(
              titleBn: 'নীতি সুদহার ও তারল্য করিডোর (Repo / SDF / SLF)',
              titleEn: 'Policy Rate (Repo) & Rate Corridor',
              valueDisplay:
                  'Repo ${mps.repoRate.toStringAsFixed(2)}% · কল মানি ${mps.callMoneyRate.toStringAsFixed(2)}%',
              badgeLabel: 'বাংলাদেশ ব্যাংক মুদ্রানীতি',
              citizenBn:
                  'নীতি সুদহার ${mps.repoRate.toStringAsFixed(2)}% থাকায় ব্যাংক ঋণের কিস্তি (EMI) ও নতুন ঋণের সুদ কিছুটা বেশি থাকতে পারে; তবে এফডিআর ও সঞ্চয়ী আমানতে তুলনামূলক আকর্ষণীয় মুনাফা মিলছে।',
              citizenEn: '',
              expertBn:
                  'SDF (${mps.sdfRate.toStringAsFixed(2)}%) থেকে SLF (${mps.slfRate.toStringAsFixed(2)}%) করিডোরের ভেতর কল মানি রেট ${mps.callMoneyRate.toStringAsFixed(2)}% (${spreadBps >= 0 ? '+' : ''}$spreadBps bps বনাম Repo) অবস্থানে রয়েছে।',
              expertEn: '',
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
                      'সুদহার করিডোর (SDF — Repo — SLF)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'বিস্তার ${mps.corridorSpreadBps} bps',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ).copyWith(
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
                      label: 'সর্বনিম্ন (SDF)',
                      value: '${mps.sdfRate.toStringAsFixed(2)}%',
                      color: emerald,
                      align: CrossAxisAlignment.start,
                    ),
                    _RatePoint(
                      label: 'নীতি হার (Repo)',
                      value: '${mps.repoRate.toStringAsFixed(2)}%',
                      color: accent,
                      align: CrossAxisAlignment.center,
                    ),
                    _RatePoint(
                      label: 'সর্বোচ্চ (SLF)',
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
                  'সাধারণ মানুষ ও ব্যাংকারদের বিশ্লেষণ দেখতে ট্যাপ করুন',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11,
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
            'সামষ্টিক অর্থনৈতিক লক্ষ্যমাত্রা বনাম প্রকৃত অর্জন',
            style: GoogleFonts.notoSansBengali(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (int i = 0; i < mps.targets.length; i++) ...[
          _TargetComparisonCard(
            target: mps.targets[i],
            onTap: () => showPolicyDualInsightSheet(
              context,
              insight: mps.targets[i].toDualInsight(),
            ),
          ),
          if (i < mps.targets.length - 1) const SizedBox(height: 9),
        ],

        const SizedBox(height: 16),

        // 4. Categorized Policy Directives (4 Expandable Accordions)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'খাতভিত্তিক নীতিমালা নির্দেশনা',
            style: GoogleFonts.notoSansBengali(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (final dir in mps.directives) ...[
          _DirectiveAccordion(
            directive: dir,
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
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        CupertinoIcons.doc_richtext,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'মূল MPS পিডিএফ',
                        style: GoogleFonts.notoSansBengali(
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
                        'এআই (AI) সারসংক্ষেপ',
                        style: GoogleFonts.notoSansBengali(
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
            style: GoogleFonts.notoSansBengali(
              fontSize: 11,
              color: AppColors.textSecondary(brightness),
            ),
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
    required this.onTap,
  });

  final MonetaryTargetMetric target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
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
                    target.titleBn,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    target.statusLabel(PolicyLanguage.bangla),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 10.5,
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
                  'অর্জন ${target.actual.toStringAsFixed(2)}%',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  ' · লক্ষ্যমাত্রা ${target.target.toStringAsFixed(2)}%',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5,
                    color: AppColors.textSecondary(brightness),
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                Text(
                  'বিস্তারিত >',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11,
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
    required this.isExpanded,
    required this.onToggle,
  });

  final MonetaryDirectiveItem directive;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);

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
                      directive.titleBn,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 14.5,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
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
                directive.summaryBn,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 12.5,
                  height: 1.48,
                  color: AppColors.textSecondary(brightness),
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
                            for (final b in directive.bulletsBn)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 7),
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
                                        style: GoogleFonts.notoSansBengali(
                                          fontSize: 13,
                                          height: 1.5,
                                          color: AppColors.textPrimary(
                                            brightness,
                                          ),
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
