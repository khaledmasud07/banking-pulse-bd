import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../models/dashboard_metric.dart';
import '../../models/policy_models.dart';
import 'delta_badge.dart';

/// Opens the interactive 6-month detail sheet for a tapped dashboard indicator.
Future<void> showMetricDetailSheet(
  BuildContext context,
  DashboardMetric metric,
) {
  return showIosModalSheet(
    context: context,
    builder: (_) => _MetricDetailBody(metric: metric),
  );
}

class _MetricDetailBody extends StatefulWidget {
  const _MetricDetailBody({required this.metric});

  final DashboardMetric metric;

  @override
  State<_MetricDetailBody> createState() => _MetricDetailBodyState();
}

class _MetricDetailBodyState extends State<_MetricDetailBody> {
  int? _selectedSpotIndex;
  PolicyLanguage _insightLang = PolicyLanguage.bangla;

  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final (sentimentFg, _) =
        resolveSentimentColors(brightness, metric.deltaSentiment);
    final lineColor = metric.deltaSentiment == DeltaSentiment.neutral
        ? AppColors.accent(brightness)
        : sentimentFg;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    final history = metric.sixMonthHistory;
    final activePoint =
        _selectedSpotIndex != null && _selectedSpotIndex! < history.length
            ? history[_selectedSpotIndex!]
            : null;

    final values = history.map((e) => e.value).toList(growable: false);
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final range = maxVal - minVal;
    final yPadding = range == 0 ? 1.0 : range * 0.28;

    final spots = List<FlSpot>.generate(
      history.length,
      (i) => FlSpot(i.toDouble(), history[i].value),
      growable: false,
    );

    final primaryBar = LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.30,
      preventCurveOverShooting: true,
      color: lineColor,
      barWidth: 3.0,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: true,
        getDotPainter: (spot, _, _, _) {
          final active = spot.x.round() == _selectedSpotIndex;
          return FlDotCirclePainter(
            radius: active ? 6.5 : 3.2,
            color: active ? lineColor : lineColor.withValues(alpha: 0.85),
            strokeWidth: active ? 3.0 : 1.5,
            strokeColor: active
                ? Colors.white
                : AppColors.secondaryCard(brightness),
          );
        },
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.24),
            lineColor.withValues(alpha: 0.0),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          metric.categoryTag,
                          style: AppTextStyles.categoryTag(brightness).copyWith(
                            color: lineColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        UpdatedBadge(label: metric.lastUpdated),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      metric.title,
                      style: AppTextStyles.title2(brightness),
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

          // Active value display (updates live on touch scrub)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    activePoint != null
                        ? (metric.id == 'crr_slr'
                            ? '${activePoint.value.toStringAsFixed(1)}% Total'
                            : metric.formatNumeric(activePoint.value))
                        : metric.value,
                    style: AppTextStyles.metricHero(brightness, large: true),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: activePoint != null
                    ? UpdatedBadge(label: activePoint.label)
                    : DeltaBadge(
                        deltaText: metric.deltaText,
                        direction: metric.deltaDirection,
                        sentiment: metric.deltaSentiment,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            activePoint != null
                ? 'Pinned ${activePoint.label} · Tap or drag another point to switch'
                : '6-month trend · Tap or drag any point to pin value',
            style: AppTextStyles.caption(brightness),
          ),

          const SizedBox(height: 18),

          // Interactive 6-month trend chart container
          Container(
            height: 224,
            padding: const EdgeInsets.fromLTRB(8, 18, 16, 10),
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border(brightness), width: 0.5),
            ),
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (history.length - 1).toDouble(),
                minY: minVal - yPadding,
                maxY: maxVal + yPadding,
                showingTooltipIndicators: _selectedSpotIndex != null
                    ? [
                        ShowingTooltipIndicators([
                          LineBarSpot(
                            primaryBar,
                            0,
                            spots[_selectedSpotIndex!],
                          ),
                        ]),
                      ]
                    : const [],
                extraLinesData: ExtraLinesData(
                  verticalLines: _selectedSpotIndex != null
                      ? [
                          VerticalLine(
                            x: _selectedSpotIndex!.toDouble(),
                            color: lineColor.withValues(alpha: 0.55),
                            strokeWidth: 1.5,
                            dashArray: const [4, 4],
                          ),
                        ]
                      : const [],
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: range == 0 ? 1.0 : range / 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.border(brightness),
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 48,
                      interval: range == 0 ? 1.0 : range / 2,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.min || value == meta.max) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            metric.formatNumeric(value),
                            textAlign: TextAlign.right,
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (value, _) {
                        final idx = value.round();
                        if (idx < 0 || idx >= history.length) {
                          return const SizedBox.shrink();
                        }
                        final isActive = idx == _selectedSpotIndex;
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            history[idx].label,
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 10.5,
                              fontWeight:
                                  isActive ? FontWeight.w700 : FontWeight.w500,
                              color: isActive
                                  ? lineColor
                                  : AppColors.textTertiary(brightness),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: false,
                  touchSpotThreshold: 28,
                  touchCallback: (event, response) {
                    final isSelectionEvent =
                        event is FlTapDownEvent ||
                        event is FlTapUpEvent ||
                        event is FlPanStartEvent ||
                        event is FlPanUpdateEvent ||
                        event is FlLongPressStart ||
                        event is FlLongPressMoveUpdate;
                    if (!isSelectionEvent) return;
                    final hitSpots = response?.lineBarSpots;
                    if (hitSpots == null || hitSpots.isEmpty) return;

                    final idx = hitSpots.first.spotIndex.clamp(
                      0,
                      history.length - 1,
                    );
                    if (idx != _selectedSpotIndex) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedSpotIndex = idx);
                    }
                  },
                  getTouchedSpotIndicator: (_, indexes) {
                    return indexes.map((_) {
                      return TouchedSpotIndicatorData(
                        FlLine(
                          color: lineColor.withValues(alpha: 0.55),
                          strokeWidth: 1.5,
                          dashArray: const [4, 4],
                        ),
                        FlDotData(
                          show: true,
                          getDotPainter: (_, _, _, _) =>
                              FlDotCirclePainter(
                            radius: 6.5,
                            color: lineColor,
                            strokeWidth: 3.0,
                            strokeColor: Colors.white,
                          ),
                        ),
                      );
                    }).toList();
                  },
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBorderRadius: BorderRadius.circular(10),
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    getTooltipColor: (_) =>
                        isDark ? const Color(0xFF2C2C2E) : Colors.black87,
                    getTooltipItems: (spots) {
                      return spots.map((spot) {
                        final idx = spot.x.round();
                        final point = history[idx];
                        return LineTooltipItem(
                          '${point.label}: ${metric.formatNumeric(point.value)}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [primaryBar],
              ),
              duration: const Duration(milliseconds: 280),
            ),
          ),

          const SizedBox(height: 16),

          // Compact range pills
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  label: '6M Low',
                  value: metric.formatNumeric(minVal),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatPill(
                  label: '6M High',
                  value: metric.formatNumeric(maxVal),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatPill(
                  label: 'Current',
                  value: metric.id == 'crr_slr'
                      ? '17.0%'
                      : metric.formatNumeric(history.last.value),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Dual-Audience Insight Card (Citizen Everyday Impact + Economist & Banker View)
          _DualAudienceMetricPanel(
            metric: metric,
            lineColor: lineColor,
            language: _insightLang,
            onLanguageChanged: (lang) {
              AppHaptics.selection();
              setState(() => _insightLang = lang);
            },
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Icon(
                CupertinoIcons.building_2_fill,
                size: 13,
                color: AppColors.textTertiary(brightness),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Source: ${metric.source}',
                  style: AppTextStyles.caption(brightness),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.secondaryCard(brightness),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(brightness), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.caption(brightness)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.headline(brightness).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DualAudienceMetricPanel extends StatelessWidget {
  const _DualAudienceMetricPanel({
    required this.metric,
    required this.lineColor,
    required this.language,
    required this.onLanguageChanged,
  });

  final DashboardMetric metric;
  final Color lineColor;
  final PolicyLanguage language;
  final ValueChanged<PolicyLanguage> onLanguageChanged;

  (String citizenBn, String citizenEn, String bankerBn) _localizedTexts() {
    switch (metric.id) {
      case 'policy_rate_repo':
        return (
          'নীতি সুদহার ${metric.value} থাকায় নতুন হোম, পার্সোনাল ও ব্যবসায়িক ঋণের সুদ কিছুটা বেশি থাকতে পারে; তবে সঞ্চয়ী হিসাব ও মেয়াদি আমানতে (FDR) তুলনামূলক ভালো মুনাফা মিলছে।',
          'With the Policy Rate at ${metric.value}, new retail and business loan EMIs stay firmer, while FDR and term deposits continue to earn attractive returns.',
          'ব্যাংকের ওভারনাইট তহবিল খরচ রেপো (${metric.value}) ও SLF করিডোরের ভেতরেই সীমাবদ্ধ; ALCO-কে সরকারি ট্রেজারি ইয়েল্ডের সাথে মিল রেখে আমানত ও ঋণের স্প্রেড রিপ্রাইস করতে হবে।',
        );
      case 'call_money_rate':
        return (
          'ব্যাংকগুলোর নিজস্ব লেনদেনের সুদহার (${metric.value}) স্থিতিশীল থাকলে দৈনন্দিন এটিএম, চেক ক্লিয়ারিং ও কার্ড সেবা নির্বিঘ্ন থাকে এবং ঋণের সুদে হঠাৎ চাপ বাড়ে না।',
          'A steady interbank call money rate (${metric.value}) keeps bank liquidity smooth so retail payments and loan pricing avoid sudden spikes.',
          metric.bankerInsight.isNotEmpty
              ? 'আন্তঃব্যাংক কল মানি রেট ${metric.value} অবস্থানে থাকায় ট্রেজারি ডেস্কে তারল্যের চাপ নিয়ন্ত্রিত আছে; SLF-এর নিচে থাকায় স্বল্পমেয়াদি ফান্ডিং সহজ হচ্ছে।'
              : metric.bankerInsight,
        );
      case 'inflation_p2p':
        return (
          'মূল্যস্ফীতি ${metric.value} হওয়ায় চাল-ডাল, তেল, যাতায়াত ও সংসার খরচে চাপ কিছুটা কমেছে কি না তা বোঝা যায়; মূল্যস্ফীতি কমতে থাকলে সাধারণ মানুষের প্রকৃত ক্রয়ক্ষমতা বাড়ে।',
          'CPI inflation at ${metric.value} directly reflects household grocery, utility, and transport cost pressure—easing inflation gradually restores purchasing power.',
          'উচ্চ মূল্যস্ফীতি (${metric.value}) চলমান থাকায় বাংলাদেশ ব্যাংক সংকোচনমূলক মুদ্রানীতি ধরে রাখতে পারে; রিয়াল পজিটিভ ডিপোজিট রেট ধরে রাখতে ট্রেজারি রিটার্ন গুরুত্বপূর্ণ।',
        );
      case 'usd_bdt_interbank':
        return (
          'ডলার দর ${metric.value} টাকায় স্থিতিশীল থাকলে আমদানি করা ভোগ্যপণ্য, জ্বালানি, ওষুধ ও বিদেশে পড়াশোনার খরচ হঠাৎ বেড়ে যাওয়ার ঝুঁকি কমে।',
          'A stable ${metric.value} USD/BDT interbank rate helps prevent sudden jumps in imported essentials, fuel, medicine, and foreign education expenses.',
          'ক্রলিং-পেগ ব্যান্ডের ভেতরে ${metric.value} দরে লেনদেন হওয়ায় AD শাখাগুলোর এলসি (LC) সেটেলমেন্ট ও NOP ম্যানেজমেন্ট তুলনামূলক পূর্বাভাসযোগ্য হয়েছে।',
        );
      case 'forex_reserve_bpm6':
        return (
          'বৈদেশিক মুদ্রার রিজার্ভ ${metric.value} শক্তিশালী থাকলে দেশের জরুরি জ্বালানি, খাদ্য ও কাঁচামাল আমদানি নির্বিঘ্ন থাকে এবং টাকার মান স্থিতিশীল থাকে।',
          'Healthy FX reserves (${metric.value}, BPM6) reassure markets that fuel, food, and essential imports can be paid smoothly without currency shocks.',
          'BPM6 ভিত্তিতে ${metric.value} নিট রিজার্ভ থাকায় বড় রাষ্ট্রায়ত্ত এলসি পেমেন্ট ও বিদেশি দায় পরিশোধে বাংলাদেশ ব্যাংকের বাজার সহায়তা সক্ষমতা মজবুত থাকে।',
        );
      case 'monthly_remittance':
        return (
          'প্রবাসী আয় (${metric.value}) বাড়লে প্রবাসীদের পরিবার সহজে ব্যাংকিং চ্যানেলে টাকা পান এবং সরকারি ২.৫% নগদ প্রণোদনার সুবিধা সচল থাকে।',
          'Strong remittance inflows (${metric.value}) bring timely banking-channel transfers to families along with the 2.5% government cash incentive.',
          'রেমিট্যান্স প্রবাহ ${metric.value} হওয়ায় ব্যাংকগুলোর ফরেক্স নস্ট্রো হিসাবের তারল্য বাড়ছে এবং আমদানি এলসি নিষ্পত্তির কিউ কমছে।',
        );
      case 'npl_ratio':
        return (
          'খেলাপি ঋণের হার (${metric.value}) কমলে বা নিয়ন্ত্রণে থাকলে ব্যাংকগুলো নিরাপদ থাকে এবং সাধারণ আমানতকারীদের অর্থের সুরক্ষা আরও জোরদার হয়।',
          'Containing non-performing loans (${metric.value}) keeps banks financially healthier and strengthens protection for everyday depositors.',
          'খাতভিত্তিক খেলাপি ঋণ ${metric.value} পর্যায়ে থাকায় BRPD মাস্টার সার্কুলার অনুযায়ী সঠিক ক্লাসিফিকেশন, প্রভিশনিং ও রিকভারি তদারকি অপরিহার্য।',
        );
      case 'crr_slr':
        return (
          'নগদ জমার হার (${metric.value}) যথাযথ থাকলে যেকোনো সময় গ্রাহক নিজের সঞ্চিত টাকা চাইলে ব্যাংক তা সহজে পরিশোধ করতে পারে।',
          'Mandatory CRR & SLR liquidity buffers (${metric.value}) ensure banks hold enough safe cash and bonds to honor customer withdrawals anytime.',
          'দ্বিসাপ্তাহিক গড় ভিত্তিতে CRR ও দৈনিক SLR সংরক্ষণ নিশ্চিত করতে ট্রেজারি ডেস্কে সরকারি বন্ড ও রিভার্স-রেপো পজিশন ব্যালান্স রাখতে হয়।',
        );
      default:
        return (
          '${metric.title} বর্তমানে ${metric.value} (${metric.deltaText}) পর্যায়ে রয়েছে, যা ব্যাংকিং সেবা ও আমানত-ঋণের বাজারে প্রভাব ফেলে।',
          '${metric.title} currently stands at ${metric.value} (${metric.deltaText}), influencing bank deposit pricing and retail credit conditions.',
          metric.bankerInsight,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final isBn = language == PolicyLanguage.bangla;
    final (citizenBn, citizenEn, bankerBn) = _localizedTexts();

    TextStyle textStyle(Color color, {double size = 13.5, FontWeight weight = FontWeight.w400}) {
      if (isBn) {
        return GoogleFonts.notoSansBengali(
          fontSize: size,
          height: 1.52,
          fontWeight: weight,
          color: color,
        );
      }
      return AppTextStyles.callout(brightness).copyWith(
        fontSize: size,
        height: 1.44,
        fontWeight: weight,
        color: color,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header + Language Switcher
        Row(
          children: [
            Icon(
              CupertinoIcons.sparkles,
              size: 14,
              color: emerald,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isBn ? 'দ্বৈত বিশ্লেষণ' : 'DUAL-AUDIENCE INSIGHT',
                style: isBn
                    ? GoogleFonts.notoSansBengali(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      )
                    : AppTextStyles.categoryTag(brightness).copyWith(
                        color: emerald,
                      ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final lang in PolicyLanguage.values)
                    GestureDetector(
                      onTap: () => onLanguageChanged(lang),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: lang == language
                              ? (isDark
                                  ? emerald.withValues(alpha: 0.25)
                                  : Colors.white)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          lang.label,
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11.5,
                            fontWeight: lang == language
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: lang == language
                                ? emerald
                                : AppColors.textSecondary(brightness),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 1. Everyday Citizen Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: emerald.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: emerald.withValues(alpha: isDark ? 0.28 : 0.18),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.person_2_fill, size: 14, color: emerald),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isBn
                          ? 'সাধারণ মানুষের জন্য (Everyday Impact)'
                          : 'Everyday Citizen Impact',
                      style: textStyle(
                        emerald,
                        size: 12.5,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                isBn ? citizenBn : citizenEn,
                style: textStyle(AppColors.textPrimary(brightness)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),

        // 2. Economist & Banker View Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: lineColor.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: lineColor.withValues(alpha: isDark ? 0.28 : 0.18),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.lightbulb_fill, size: 14, color: lineColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isBn
                          ? 'অর্থনীতিবিদ ও ব্যাংকার বিশ্লেষণ'
                          : 'Economist & Banker View',
                      style: textStyle(
                        lineColor,
                        size: 12.5,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                isBn ? bankerBn : metric.bankerInsight,
                style: textStyle(AppColors.textPrimary(brightness)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
