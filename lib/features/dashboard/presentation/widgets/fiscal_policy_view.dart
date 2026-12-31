import 'dart:math' as math;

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

/// 100% Bangla Fiscal Policy (Ministry of Finance National Budget) view
/// featuring FY switcher, Revenue vs. Expenditure YoY comparison bars, Top
/// Sectoral allocations, Deficit & Bank Borrowing YoY, Tax/Excise quick table,
/// interactive stacked financing bar, 5 expandable cards, and Budget PDF/AI.
class FiscalPolicyView extends ConsumerStatefulWidget {
  const FiscalPolicyView({super.key});

  @override
  ConsumerState<FiscalPolicyView> createState() => _FiscalPolicyViewState();
}

class _FiscalPolicyViewState extends ConsumerState<FiscalPolicyView> {
  int _selectedFinancingIndex = 0;
  final Set<String> _expandedHighlights = {'income_tax', 'excise_duty'};

  String _formatCroreBn(double crore) {
    final rounded = crore.round();
    final s = rounded.toString();
    if (s.length <= 3) return '৳$s কোটি';
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final grouped = rest.replaceAllMapped(
      RegExp(r'(\d+?)(?=(\d{2})+$)'),
      (m) => '${m[1]},',
    );
    return '৳$grouped,$last3 কোটি';
  }

  String _bnPeriodMonths(FiscalPolicyBudget budget) {
    return budget.fyKey == 'fy_2025_26'
        ? 'জুলাই ২০২৫ – জুন ২০২৬'
        : 'জুলাই ২০২৬ – জুন ২০২৭';
  }

  CircularModel _asBudgetCircular(FiscalPolicyBudget budget) {
    return CircularModel(
      id: 'budget_${budget.fyKey}_v2',
      circularNumber: 'অর্থ মন্ত্রণালয় বাজেট · ${budget.label}',
      department: BbDepartment.dos,
      title: 'জাতীয় বাজেট ও বক্তৃতা (${_bnPeriodMonths(budget)})',
      summary:
          'মোট বাজেট ${_formatCroreBn(budget.totalBudgetCrore)}, রাজস্ব লক্ষ্যমাত্রা ${_formatCroreBn(budget.revenueTargetCrore)}, ঘাটতি GDP-এর ${budget.deficitGdpPct.toStringAsFixed(2)}% এবং ব্যাংক ঋণ ${_formatCroreBn(budget.bankBorrowingCrore)}।',
      keyHighlights: [
        for (final h in budget.highlights.take(4))
          '${h.titleBn}: ${h.headlineValue}',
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
        title: 'অর্থ মন্ত্রণালয় বাজেট (${budget.label})',
        url: url ??
            'https://mof.gov.bd/pages/budget-mofs?filters=%7B%22budget_category%22%3A%2269402ff43a9d8304af772aad%22%7D',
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

    final budget = budgets.firstWhere(
      (b) => b.fyKey == selectedFy,
      orElse: () => budgets.first,
    );
    final prevBudget = budgets.length > 1
        ? budgets.firstWhere(
            (b) => b.fyKey != budget.fyKey,
            orElse: () => budgets.last,
          )
        : budget;

    final totalFin = budget.totalFinancingCrore > 0
        ? budget.totalFinancingCrore
        : 1.0;
    final financingSegments = [
      (
        labelBn: 'ব্যাংক খাত থেকে ঋণ',
        crore: budget.bankBorrowingCrore,
        pct: (budget.bankBorrowingCrore / totalFin) * 100,
        color: accent,
        citizenBn:
            'সরকার ব্যাংক থেকে বেশি ঋণ নিলে সাধারণ গ্রাহক ও ব্যবসায়ীদের জন্য ঋণপ্রবাহ কিছুটা সীমিত হতে পারে।',
        expertBn:
            'ব্যাংক ব্যবস্থা থেকে ${_formatCroreBn(budget.bankBorrowingCrore)} ঋণ ট্রেজারি বিল ও বন্ড ইল্ডে চাপ রাখতে পারে।',
      ),
      (
        labelBn: 'সঞ্চয়পত্র ও নন-ব্যাংক ঋণ',
        crore: budget.nonBankBorrowingCrore,
        pct: (budget.nonBankBorrowingCrore / totalFin) * 100,
        color: amber,
        citizenBn:
            'সঞ্চয়পত্র বিক্রি সংযত রেখে ব্যাংক আমানত ও সরকারি ট্রেজারি বন্ডে বিনিয়োগ উৎসাহিত করা হচ্ছে।',
        expertBn:
            'ব্যাংক-বহির্ভূত উৎস থেকে ${_formatCroreBn(budget.nonBankBorrowingCrore)} ঋণ দীর্ঘমেয়াদি সুদের ব্যয় কমাতে সহায়ক।',
      ),
      (
        labelBn: 'বৈদেশিক ঋণ ও অনুদান',
        crore: budget.foreignBorrowingCrore,
        pct: (budget.foreignBorrowingCrore / totalFin) * 100,
        color: emerald,
        citizenBn:
            'বৈদেশিক ঋণ ও সহায়তা দেশের রিজার্ভ বাড়িয়ে আমদানি খরচ ও ডলারের দর স্থিতিশীল রাখতে সাহায্য করে।',
        expertBn:
            '${_formatCroreBn(budget.foreignBorrowingCrore)} বৈদেশিক অর্থায়ন অভ্যন্তরীণ ক্রাউডিং-আউট কমায় ও রিজার্ভ শক্তিশালী করে।',
      ),
    ];

    final activeSeg = financingSegments[
        _selectedFinancingIndex.clamp(0, financingSegments.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Fiscal Year Header & Switcher (100% বাংলা)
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
                      'জাতীয় বাজেট · অর্থ মন্ত্রণালয় (MoF)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: indigo,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${budget.label} · ${_bnPeriodMonths(budget)}',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
                      child: Text('${b.label} (${_bnPeriodMonths(b)})'),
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
        ),

        const SizedBox(height: 12),

        // 2. Budget Size, Revenue & Deficit Animated Summary + Stacked Financing Bar
        BouncingTap(
          onTap: () => showPolicyDualInsightSheet(
            context,
            insight: PolicyDualInsight(
              titleBn: 'জাতীয় বাজেটের আকার ও ঘাটতি অর্থায়ন',
              titleEn: 'Budget Deficit & Bank Borrowing',
              valueDisplay:
                  '${_formatCroreBn(budget.totalBudgetCrore)} · ঘাটতি GDP-এর ${budget.deficitGdpPct.toStringAsFixed(2)}%',
              badgeLabel: budget.label,
              citizenBn:
                  'বাজেট ঘাটতি GDP-এর ${budget.deficitGdpPct.toStringAsFixed(2)}% এ সীমিত রাখায় নিত্যপণ্যের মূল্যস্ফীতি ও ব্যাংক সুদের চাপ কমাতে সাহায্য করবে।',
              citizenEn: '',
              expertBn:
                  'মোট রাজস্ব ${_formatCroreBn(budget.revenueTargetCrore)} (NBR ${_formatCroreBn(budget.nbrRevenueCrore)}) ও ঘাটতি ${_formatCroreBn(budget.deficitCrore)}; ব্যাংক ঋণ ${_formatCroreBn(budget.bankBorrowingCrore)}।',
              expertEn: '',
              technicalNote:
                  'ঘাটতি / GDP অনুপাত: ${budget.deficitGdpPct.toStringAsFixed(2)}%',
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
                  'বাজেটের আকার ও ঘাটতি অর্থায়ন',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: indigo,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AnimatedBudgetStat(
                        label: 'মোট বাজেট',
                        targetCrore: budget.totalBudgetCrore,
                        formatter: _formatCroreBn,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _AnimatedBudgetStat(
                        label: 'রাজস্ব লক্ষ্যমাত্রা',
                        targetCrore: budget.revenueTargetCrore,
                        formatter: _formatCroreBn,
                        color: emerald,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'বাজেট ঘাটতি',
                            style: GoogleFonts.notoSansBengali(
                              fontSize: 11,
                              color: AppColors.textSecondary(brightness),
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
                  'ঘাটতি অর্থায়ন (বিস্তারিত দেখতে খণ্ডে ট্যাপ করুন)',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 8),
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
                            flex: math.max(
                              1,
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
                              activeSeg.labelBn,
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(brightness),
                              ),
                            ),
                          ),
                          Text(
                            '${_formatCroreBn(activeSeg.crore)} (${activeSeg.pct.toStringAsFixed(1)}%)',
                            style: GoogleFonts.notoSansBengali(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: activeSeg.color,
                            ).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        activeSeg.citizenBn,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 12.5,
                          height: 1.48,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // 3. আয় বনাম ব্যয় (Revenue vs Expenditure YoY Comparison Card)
        _RevenueExpenditureYoyCard(
          budget: budget,
          prevBudget: prevBudget,
          formatCrore: _formatCroreBn,
        ),

        const SizedBox(height: 12),

        // 4. খাতভিত্তিক বরাদ্দ (Top 6 Sectoral Mini-Bars)
        const _SectoralAllocationsCard(),

        const SizedBox(height: 12),

        // 5. ঘাটতি ও ব্যাংক ঋণ তুলনা (FY vs Prev FY YoY)
        _DeficitBorrowingYoyCard(
          budget: budget,
          prevBudget: prevBudget,
          formatCrore: _formatCroreBn,
        ),

        const SizedBox(height: 12),

        // 6. কর ও আবগারি শুল্ক কুইক টেবিল (Personal Tax + Excise Slabs)
        _TaxExciseQuickTable(isFY27: budget.fyKey != 'fy_2025_26'),

        const SizedBox(height: 14),

        // 7. নাগরিক ও ব্যাংকারদের জন্য কর ও ব্যাংকিং হাইলাইটস (5 Expandable Cards)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'নাগরিক ও ব্যাংকারদের মূল কর ও বাজেট নির্দেশনা',
            style: GoogleFonts.notoSansBengali(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        for (final item in budget.highlights) ...[
          _FiscalHighlightAccordion(
            item: item,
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
            ),
          ),
          const SizedBox(height: 9),
        ],

        const SizedBox(height: 8),

        // 8. Official MoF Budget PDF & AI Briefing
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
                        'মূল বাজেট পিডিএফ',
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

class _RevenueExpenditureYoyCard extends StatelessWidget {
  const _RevenueExpenditureYoyCard({
    required this.budget,
    required this.prevBudget,
    required this.formatCrore,
  });

  final FiscalPolicyBudget budget;
  final FiscalPolicyBudget prevBudget;
  final String Function(double) formatCrore;

  String _deltaBadge(double current, double prev) {
    if (prev <= 0 || budget.fyKey == prevBudget.fyKey) return 'লক্ষ্যমাত্রা';
    final pct = ((current - prev) / prev) * 100;
    final sign = pct >= 0 ? '+' : '';
    return '$sign${pct.toStringAsFixed(1)}% YoY';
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

    final is27 = budget.fyKey != 'fy_2025_26';
    final adpCrore = is27 ? 230000.0 : 265000.0;
    final operatingCrore = budget.totalBudgetCrore - adpCrore;
    final maxScale = math.max(budget.totalBudgetCrore, prevBudget.totalBudgetCrore);

    final rows = [
      (
        label: 'মোট বাজেট ব্যয়',
        val: budget.totalBudgetCrore,
        badge: _deltaBadge(budget.totalBudgetCrore, prevBudget.totalBudgetCrore),
        color: indigo,
      ),
      (
        label: 'পরিচালন ব্যয় (Operating)',
        val: operatingCrore,
        badge: '৬৭%–৭১% অংশ',
        color: accent,
      ),
      (
        label: 'উন্নয়ন ব্যয় (ADP)',
        val: adpCrore,
        badge: _deltaBadge(adpCrore, is27 ? 265000 : 230000),
        color: amber,
      ),
      (
        label: 'মোট রাজস্ব (NBR + কর-বহির্ভূত)',
        val: budget.revenueTargetCrore,
        badge: _deltaBadge(
          budget.revenueTargetCrore,
          prevBudget.revenueTargetCrore,
        ),
        color: emerald,
      ),
    ];

    return Container(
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
              Expanded(
                child: Text(
                  'আয় বনাম ব্যয় তুলনা (${budget.label})',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
              ),
              Text(
                'NBR: ${formatCrore(budget.nbrRevenueCrore)}',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: emerald,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < rows.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    rows[i].label,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: rows[i].color.withValues(alpha: isDark ? 0.22 : 0.11),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    rows[i].badge,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: rows[i].color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatCrore(rows[i].val),
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(brightness),
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: (rows[i].val / maxScale).clamp(0.08, 1.0),
              ),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, ratio, _) => ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: AppColors.neutralFill(brightness),
                  valueColor: AlwaysStoppedAnimation<Color>(rows[i].color),
                ),
              ),
            ),
            if (i < rows.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SectoralAllocationsCard extends StatelessWidget {
  const _SectoralAllocationsCard();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final amber = AppColors.warning(brightness);
    final isDark = brightness == Brightness.dark;
    final indigo =
        isDark ? AppColors.systemIndigoDark : AppColors.systemIndigoLight;

    final sectors = [
      (name: 'সামাজিক নিরাপত্তা (Social Safety Net)', pct: 16.3, color: emerald),
      (name: 'শিক্ষা ও প্রযুক্তি', pct: 14.2, color: accent),
      (name: 'পরিবহন ও অবকাঠামো', pct: 10.8, color: indigo),
      (name: 'বিদ্যুৎ ও জ্বালানি', pct: 6.1, color: amber),
      (name: 'কৃষি ও পল্লী উন্নয়ন', pct: 5.9, color: emerald),
      (name: 'স্বাস্থ্যসেবা ও পরিবার কল্যাণ', pct: 5.4, color: accent),
    ];

    return Container(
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
            'খাতভিত্তিক বরাদ্দ (শীর্ষ খাতসমূহ)',
            style: GoogleFonts.notoSansBengali(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(brightness),
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < sectors.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    sectors[i].name,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                Text(
                  '${sectors[i].pct.toStringAsFixed(1)}%',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontWeight: FontWeight.w800,
                    color: sectors[i].color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: (sectors[i].pct / 20.0).clamp(0.1, 1.0),
              ),
              duration: const Duration(milliseconds: 580),
              curve: Curves.easeOutCubic,
              builder: (context, ratio, _) => ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 5.5,
                  backgroundColor: AppColors.neutralFill(brightness),
                  valueColor: AlwaysStoppedAnimation<Color>(sectors[i].color),
                ),
              ),
            ),
            if (i < sectors.length - 1) const SizedBox(height: 9),
          ],
        ],
      ),
    );
  }
}

class _DeficitBorrowingYoyCard extends StatelessWidget {
  const _DeficitBorrowingYoyCard({
    required this.budget,
    required this.prevBudget,
    required this.formatCrore,
  });

  final FiscalPolicyBudget budget;
  final FiscalPolicyBudget prevBudget;
  final String Function(double) formatCrore;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final amber = AppColors.warning(brightness);

    final items = [
      (
        title: 'ব্যাংক ঋণ (Bank Borrowing)',
        curr: budget.bankBorrowingCrore,
        prev: prevBudget.bankBorrowingCrore,
        color: accent,
      ),
      (
        title: 'সঞ্চয়পত্র ও নন-ব্যাংক ঋণ',
        curr: budget.nonBankBorrowingCrore,
        prev: prevBudget.nonBankBorrowingCrore,
        color: amber,
      ),
      (
        title: 'বৈদেশিক ঋণ ও সহায়তা',
        curr: budget.foreignBorrowingCrore,
        prev: prevBudget.foreignBorrowingCrore,
        color: emerald,
      ),
    ];

    final maxVal = math.max(
      145000.0,
      math.max(budget.bankBorrowingCrore, prevBudget.bankBorrowingCrore),
    );

    return Container(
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
              Expanded(
                child: Text(
                  'ঘাটতি ও ব্যাংক ঋণ তুলনা (YoY)',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
              ),
              Text(
                '${budget.label} বনাম ${prevBudget.label}',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 10.5,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < items.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    items[i].title,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                Text(
                  formatCrore(items[i].curr),
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: items[i].color,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (items[i].curr / maxVal).clamp(0.06, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.neutralFill(brightness),
                valueColor: AlwaysStoppedAnimation<Color>(items[i].color),
              ),
            ),
            if (budget.fyKey != prevBudget.fyKey) ...[
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (items[i].prev / maxVal).clamp(0.06, 1.0),
                        minHeight: 4,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.textTertiary(brightness),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'পূর্বের অর্থবছর: ${formatCrore(items[i].prev)}',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 10,
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ],
            if (i < items.length - 1) const SizedBox(height: 11),
          ],
        ],
      ),
    );
  }
}

class _TaxExciseQuickTable extends StatelessWidget {
  const _TaxExciseQuickTable({required this.isFY27});

  final bool isFY27;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);

    final taxLimits = [
      ('সাধারণ করদাতা', isFY27 ? '৳৩,৭৫,০০০' : '৳৩,৫০,০০০'),
      ('নারী ও ৬৫+ প্রবীণ নাগরিক', isFY27 ? '৳৪,২৫,০০০' : '৳৪,০০,০০০'),
      ('প্রতিবন্ধী ও গেজেটভুক্ত মুক্তিযোদ্ধা', '৳৫,০০,০০০'),
    ];

    const exciseSlabs = [
      ('৳১ লক্ষ পর্যন্ত', '৳০ (মওকুফ)'),
      ('৳১ লক্ষ – ৳৫ লক্ষ', '৳১৫০'),
      ('৳৫ লক্ষ – ৳১০ লক্ষ', '৳৫০০'),
      ('৳১০ লক্ষ – ৳১ কোটি', '৳৩,০০০'),
      ('৳১ কোটি – ৳৫ কোটি', '৳১৫,০০০'),
      ('৳৫ কোটির উপরে', '৳৫০,০০০'),
    ];

    return Container(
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
            'করমুক্ত সীমা ও ব্যাংক আবগারি শুল্ক টেবিল',
            style: GoogleFonts.notoSansBengali(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(brightness),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'ব্যক্তিগত করমুক্ত আয়সীমা',
            style: GoogleFonts.notoSansBengali(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: emerald,
            ),
          ),
          const SizedBox(height: 6),
          for (final (cat, val) in taxLimits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cat,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                  Text(
                    val,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: emerald,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Divider(height: 1, color: AppColors.border(brightness)),
          const SizedBox(height: 10),
          Text(
            'ব্যাংক হিসাবের আবগারি শুল্ক (বছরে সর্বোচ্চ স্থিতি অনুযায়ী)',
            style: GoogleFonts.notoSansBengali(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 6),
          for (final (slab, fee) in exciseSlabs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3.5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      slab,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                  Text(
                    fee,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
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
          style: GoogleFonts.notoSansBengali(
            fontSize: 11,
            color: AppColors.textSecondary(brightness),
          ),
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
              style: GoogleFonts.notoSansBengali(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: color,
              ).copyWith(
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
    required this.isExpanded,
    required this.onToggle,
    required this.onInspect,
  });

  final FiscalHighlightItem item;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onInspect;

  String _bnBadge(String key) {
    return switch (key) {
      'income_tax' => 'ব্যক্তিগত কর',
      'excise_duty' => 'ব্যাংক শুল্ক',
      'deposit_tax' => 'সঞ্চয় কর',
      'corp_tax' => 'ব্যাংক ও CFO',
      'adp_subsidy' => 'বাজেট বরাদ্দ',
      _ => 'নীতি তথ্য',
    };
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: isDark ? 0.22 : 0.11),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      _bnBadge(item.key),
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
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
                item.titleBn,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14.5,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(brightness),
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
                              item.citizenBn,
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 13,
                                height: 1.5,
                                color: AppColors.textPrimary(brightness),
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
                                'নাগরিক ও অর্থনীতিবিদ বিশ্লেষণ >',
                                style: GoogleFonts.notoSansBengali(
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
