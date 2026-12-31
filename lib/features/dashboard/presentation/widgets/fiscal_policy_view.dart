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

/// Detailed Fiscal Policy (Ministry of Finance National Budget) sub-view
/// featuring FY switcher, animated budget counters, interactive stacked deficit
/// financing bar, 5 expandable citizen/banker highlights, and Budget PDF/AI.
class FiscalPolicyView extends ConsumerStatefulWidget {
  const FiscalPolicyView({super.key});

  @override
  ConsumerState<FiscalPolicyView> createState() => _FiscalPolicyViewState();
}

class _FiscalPolicyViewState extends ConsumerState<FiscalPolicyView> {
  int _selectedFinancingIndex = 0;
  final Set<String> _expandedHighlights = {'income_tax', 'excise_duty'};

  String _formatCrore(double crore) {
    final rounded = crore.round();
    final s = rounded.toString();
    if (s.length <= 3) return '৳$s Cr';
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final grouped = rest.replaceAllMapped(
      RegExp(r'(\d+?)(?=(\d{2})+$)'),
      (m) => '${m[1]},',
    );
    return '৳$grouped,$last3 Cr';
  }

  CircularModel _asBudgetCircular(FiscalPolicyBudget budget) {
    return CircularModel(
      id: 'budget_${budget.fyKey}',
      circularNumber: 'MoF Budget · ${budget.label}',
      department: BbDepartment.dos,
      title: 'National Budget in Brief (${budget.periodMonths})',
      summary:
          'Total Budget ${_formatCrore(budget.totalBudgetCrore)}, Revenue Target ${_formatCrore(budget.revenueTargetCrore)}, Deficit ${budget.deficitGdpPct.toStringAsFixed(2)}% of GDP, Bank Borrowing ${_formatCrore(budget.bankBorrowingCrore)}.',
      keyHighlights: [
        for (final h in budget.highlights.take(4))
          '${h.titleEn}: ${h.headlineValue}',
      ],
      issueDate: DateTime(2026, 6, 4),
      effectiveDate: DateTime(2026, 7, 1),
      status: CircularStatus.active,
      keywords: const ['Budget', 'Excise Duty', 'Income Tax', 'Bank Borrowing'],
      pdfUrl: budget.pdfUrl,
      isMaster: true,
    );
  }

  void _openBudgetPdf(FiscalPolicyBudget budget) {
    final url = budget.pdfUrl;
    if (url != null && url.toLowerCase().contains('.pdf')) {
      pushPdfViewer(context, _asBudgetCircular(budget));
    } else {
      pushPortalWebView(
        context,
        title: 'MoF Budget (${budget.label})',
        url: url ?? 'https://mof.gov.bd',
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
    final indigo =
        isDark ? AppColors.systemIndigoDark : AppColors.systemIndigoLight;

    final budgets = ref.watch(fiscalBudgetsProvider);
    final selectedFy = ref.watch(selectedFiscalYearKeyProvider);
    final lang = ref.watch(policyLanguageProvider);
    final isBn = lang == PolicyLanguage.bangla;

    final budget = budgets.firstWhere(
      (b) => b.fyKey == selectedFy,
      orElse: () => budgets.first,
    );

    final totalFin = budget.totalFinancingCrore > 0
        ? budget.totalFinancingCrore
        : 1.0;
    final financingSegments = [
      (
        label: 'Bank Borrowing Target',
        labelBn: 'ব্যাংক থেকে ঋণ লক্ষ্যমাত্রা',
        crore: budget.bankBorrowingCrore,
        pct: (budget.bankBorrowingCrore / totalFin) * 100,
        color: accent,
        citizenBn:
            'সরকার ব্যাংক থেকে বেশি ঋণ নিলে সাধারণ গ্রাহক ও ব্যবসায়ীদের জন্য ব্যাংক ঋণ কিছুটা কমে যেতে পারে।',
        citizenEn:
            'Heavy government borrowing from banks can leave tighter liquidity for household and SME loans.',
        expertBn:
            'ব্যাংক ব্যবস্থা থেকে ${budget.bankBorrowingCrore.round()} কোটি টাকা ঋণ ট্রেজারি বিল/বন্ড ইল্ডে চাপ রাখতে পারে।',
        expertEn:
            'Treasury desks must absorb ৳${(budget.bankBorrowingCrore / 1000).toStringAsFixed(1)}K Cr G-Sec issuance, shaping SLR yields.',
      ),
      (
        label: 'Non-Bank (Sanchayapatra)',
        labelBn: 'সঞ্চয়পত্র ও ব্যাংক-বহির্ভূত ঋণ',
        crore: budget.nonBankBorrowingCrore,
        pct: (budget.nonBankBorrowingCrore / totalFin) * 100,
        color: amber,
        citizenBn:
            'সঞ্চয়পত্র বিক্রি সীমিত রেখে ব্যাংক আমানত ও বন্ড বাজারে ভারসাম্য বজায় রাখা হচ্ছে।',
        citizenEn:
            'Moderate Sanchayapatra targets encourage citizens to use formal bank deposits and treasury bills.',
        expertBn:
            'ব্যাংক-বহির্ভূত ঋণ (${budget.nonBankBorrowingCrore.round()} কোটি টাকা) সুদের বোঝা কমাতে সহায়ক।',
        expertEn:
            'Contained NSC net sales lower long-term sovereign interest costs and aid monetary transmission.',
      ),
      (
        label: 'Foreign Loans & Grants',
        labelBn: 'বৈদেশিক ঋণ ও অনুদান',
        crore: budget.foreignBorrowingCrore,
        pct: (budget.foreignBorrowingCrore / totalFin) * 100,
        color: emerald,
        citizenBn:
            'বিদেশি ঋণ ও সহায়তা বৈদেশিক মুদ্রার রিজার্ভ বাড়িয়ে আমদানি ও ডলারের দর স্থিতিশীল রাখে।',
        citizenEn:
            'External budget financing supports FX reserves, helping stabilize import costs and USD/BDT.',
        expertBn:
            '${budget.foreignBorrowingCrore.round()} কোটি টাকার বৈদেশিক অর্থায়ন অভ্যন্তরীণ ক্রাউডিং-আউট কমায় ও BPM6 রিজার্ভ বাড়ায়।',
        expertEn:
            'Concessional multilateral flows cushion FX reserves and reduce domestic G-Sec crowding-out.',
      ),
    ];

    final activeSeg =
        financingSegments[_selectedFinancingIndex.clamp(0, financingSegments.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Fiscal Year Header & Switcher + বাংলা/English Toggle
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
                          'NATIONAL BUDGET · MINISTRY OF FINANCE',
                          style: AppTextStyles.categoryTag(brightness).copyWith(
                            color: indigo,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${budget.label} · ${budget.periodMonths}',
                          style: AppTextStyles.headline(brightness).copyWith(
                            fontSize: 16,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    initialValue: budget.fyKey,
                    onSelected: (key) {
                      AppHaptics.selection();
                      ref.read(selectedFiscalYearKeyProvider.notifier).select(key);
                    },
                    itemBuilder: (_) => [
                      for (final b in budgets)
                        PopupMenuItem<String>(
                          value: b.fyKey,
                          child: Text('${b.label} (${b.periodMonths})'),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: indigo.withValues(alpha: isDark ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: indigo.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            budget.label,
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w700,
                              color: indigo,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            CupertinoIcons.chevron_down,
                            size: 13,
                            color: indigo,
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

        // 2. Budget Size, Revenue & Deficit Animated Summary + Stacked Financing Bar
        BouncingTap(
          onTap: () => showPolicyDualInsightSheet(
            context,
            initialLanguage: lang,
            insight: PolicyDualInsight(
              titleBn: 'জাতীয় বাজেট ও ঘাটতি অর্থায়ন',
              titleEn: 'Budget Deficit & Bank Borrowing',
              valueDisplay:
                  '${_formatCrore(budget.totalBudgetCrore)} · Deficit ${budget.deficitGdpPct.toStringAsFixed(2)}% GDP',
              badgeLabel: budget.label,
              citizenBn:
                  'বাজেট ঘাটতি জিডিপির ${budget.deficitGdpPct.toStringAsFixed(2)}% এ সীমিত রাখায় নিত্যপণ্যের মূল্যস্ফীতি ও সুদহারের চাপ কমাতে সাহায্য করবে।',
              citizenEn:
                  'Keeping the budget deficit at ${budget.deficitGdpPct.toStringAsFixed(2)}% of GDP helps curb inflation and keeps borrowing sustainable.',
              expertBn:
                  'মোট রাজস্ব ${_formatCrore(budget.revenueTargetCrore)} (এনবিআর ${_formatCrore(budget.nbrRevenueCrore)}) ও ঘাটতি ${_formatCrore(budget.deficitCrore)}; ব্যাংক ঋণ ${_formatCrore(budget.bankBorrowingCrore)}।',
              expertEn:
                  'NBR revenue ${_formatCrore(budget.nbrRevenueCrore)} + Non-Tax ${_formatCrore(budget.nonTaxRevenueCrore)}; deficit financed 50% via bank G-Secs and 38% foreign flows.',
              technicalNote:
                  'Deficit Share of GDP: ${budget.deficitGdpPct.toStringAsFixed(2)}%',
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
                Text(
                  'BUDGET SIZE & DEFICIT FINANCING',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: indigo,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AnimatedBudgetStat(
                        label: 'Total Budget',
                        targetCrore: budget.totalBudgetCrore,
                        formatter: _formatCrore,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _AnimatedBudgetStat(
                        label: 'Revenue Target',
                        targetCrore: budget.revenueTargetCrore,
                        formatter: _formatCrore,
                        color: emerald,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Budget Deficit',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0,
                              end: budget.deficitGdpPct,
                            ),
                            duration: const Duration(milliseconds: 650),
                            curve: Curves.easeOutCubic,
                            builder: (context, val, _) => Text(
                              '${val.toStringAsFixed(2)}% GDP',
                              style: AppTextStyles.headline(brightness).copyWith(
                                fontSize: 14.5,
                                color: amber,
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
                ),
                const SizedBox(height: 14),
                Text(
                  isBn
                      ? 'ঘাটতি অর্থায়ন (বিস্তারিত দেখতে খণ্ডে ট্যাপ করুন)'
                      : 'DEFICIT FINANCING (TAP SEGMENT TO INSPECT)',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 8),
                // Interactive Stacked Financing Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 22,
                    child: Row(
                      children: [
                        for (int idx = 0;
                            idx < financingSegments.length;
                            idx++)
                          Expanded(
                            flex: mathMaxOne(
                              financingSegments[idx].pct.round(),
                            ),
                            child: GestureDetector(
                              onTap: () {
                                AppHaptics.selection();
                                setState(() => _selectedFinancingIndex = idx);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                decoration: BoxDecoration(
                                  color: financingSegments[idx].color.withValues(
                                    alpha: _selectedFinancingIndex == idx
                                        ? 1.0
                                        : 0.55,
                                  ),
                                  border: _selectedFinancingIndex == idx
                                      ? Border.all(
                                          color: Colors.white,
                                          width: 1.5,
                                        )
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${financingSegments[idx].pct.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Pinned Interactive Tooltip Box for Selected Financing Segment
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: activeSeg.color.withValues(
                      alpha: isDark ? 0.16 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: activeSeg.color.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: activeSeg.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              isBn ? activeSeg.labelBn : activeSeg.label,
                              style: AppTextStyles.subheadline(brightness)
                                  .copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(brightness),
                              ),
                            ),
                          ),
                          Text(
                            '${_formatCrore(activeSeg.crore)} (${activeSeg.pct.toStringAsFixed(1)}%)',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w800,
                              color: activeSeg.color,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        isBn ? activeSeg.citizenBn : activeSeg.expertEn,
                        style: (isBn
                                ? GoogleFonts.notoSansBengali(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: AppColors.textPrimary(brightness),
                                  )
                                : AppTextStyles.caption(brightness).copyWith(
                                    fontSize: 12,
                                    color: AppColors.textPrimary(brightness),
                                  )),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 3. Citizen & Banker Tax / Banking Highlights (5 Expandable Cards)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'CITIZEN & BANKER TAX HIGHLIGHTS',
            style: AppTextStyles.categoryTag(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (final item in budget.highlights) ...[
          _FiscalHighlightAccordion(
            item: item,
            lang: lang,
            isExpanded: _expandedHighlights.contains(item.key),
            onToggle: () {
              AppHaptics.light();
              setState(() {
                if (!_expandedHighlights.add(item.key)) {
                  _expandedHighlights.remove(item.key);
                }
              });
            },
            onInspect: () => showPolicyDualInsightSheet(
              context,
              insight: item.toDualInsight(),
              initialLanguage: lang,
            ),
          ),
          const SizedBox(height: 9),
        ],

        const SizedBox(height: 8),

        // 4. Official MoF Budget in Brief PDF & AI Briefing
        Row(
          children: [
            Expanded(
              child: BouncingTap(
                onTap: () => _openBudgetPdf(budget),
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
                        'Budget in Brief PDF',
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
                onTap: () => showAiSummarySheet(
                  context,
                  circular: _asBudgetCircular(budget),
                ),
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

  int mathMaxOne(int v) => v < 1 ? 1 : v;
}

class _AnimatedBudgetStat extends StatelessWidget {
  const _AnimatedBudgetStat({
    required this.label,
    required this.targetCrore,
    required this.formatter,
    required this.color,
  });

  final String label;
  final double targetCrore;
  final String Function(double) formatter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption(brightness).copyWith(fontSize: 10.5),
        ),
        const SizedBox(height: 3),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: targetCrore),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, val, _) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatter(val),
              style: AppTextStyles.headline(brightness).copyWith(
                fontSize: 14.5,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FiscalHighlightAccordion extends StatelessWidget {
  const _FiscalHighlightAccordion({
    required this.item,
    required this.lang,
    required this.isExpanded,
    required this.onToggle,
    required this.onInspect,
  });

  final FiscalHighlightItem item;
  final PolicyLanguage lang;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final isBn = lang == PolicyLanguage.bangla;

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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7.5,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: isDark ? 0.22 : 0.11),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      item.badgeLabel,
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        fontSize: 9,
                        color: emerald,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    item.headlineValue,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w800,
                      color: accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 14,
                    color: AppColors.textTertiary(brightness),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isBn ? item.titleBn : item.titleEn,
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
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: !isExpanded
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isBn ? item.citizenBn : item.citizenEn,
                              style: isBn
                                  ? GoogleFonts.notoSansBengali(
                                      fontSize: 13,
                                      height: 1.48,
                                      color: AppColors.textPrimary(brightness),
                                    )
                                  : AppTextStyles.caption(brightness).copyWith(
                                      fontSize: 12.5,
                                      color: AppColors.textPrimary(brightness),
                                      height: 1.4,
                                    ),
                            ),
                            if (item.slabs.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              for (final slab in item.slabs)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    '• $slab',
                                    style: AppTextStyles.caption(brightness)
                                        .copyWith(
                                      fontSize: 11.5,
                                      color:
                                          AppColors.textSecondary(brightness),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                            const SizedBox(height: 8),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              minimumSize: Size.zero,
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              onPressed: onInspect,
                              child: Text(
                                isBn
                                    ? 'নাগরিক ও অর্থনীতিবিদ বিশ্লেষণ >'
                                    : 'Citizen & Economist View >',
                                style: AppTextStyles.caption(brightness)
                                    .copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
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
