import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../models/dashboard_metric.dart';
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
  int? _selectedIndex;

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
        _selectedIndex != null && _selectedIndex! < history.length
            ? history[_selectedIndex!]
            : null;

    final values = history.map((e) => e.value).toList(growable: false);
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final range = maxVal - minVal;
    final yPadding = range == 0 ? 1.0 : range * 0.28;

    return SingleChildScrollView(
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
                ? 'Selected observation · Release chart to reset'
                : '6-month trend · Touch & drag chart to inspect points',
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
              border: Border.all(color: AppColors.border(brightness), width: 1),
            ),
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (history.length - 1).toDouble(),
                minY: minVal - yPadding,
                maxY: maxVal + yPadding,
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
                        final isActive = idx == _selectedIndex;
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
                  handleBuiltInTouches: true,
                  touchCallback: (event, response) {
                    if (!event.isInterestedForInteractions ||
                        response?.lineBarSpots == null ||
                        response!.lineBarSpots!.isEmpty) {
                      if (_selectedIndex != null) {
                        setState(() => _selectedIndex = null);
                      }
                      return;
                    }
                    final idx = response.lineBarSpots!.first.x.round();
                    if (idx != _selectedIndex) {
                      AppHaptics.selection();
                      setState(() => _selectedIndex = idx);
                    }
                  },
                  getTouchedSpotIndicator: (_, indexes) {
                    return indexes.map((_) {
                      return TouchedSpotIndicatorData(
                        FlLine(
                          color: lineColor.withValues(alpha: 0.45),
                          strokeWidth: 1.5,
                          dashArray: const [4, 4],
                        ),
                        FlDotData(
                          show: true,
                          getDotPainter: (_, _, _, _) =>
                              FlDotCirclePainter(
                            radius: 5.5,
                            color: lineColor,
                            strokeWidth: 2.5,
                            strokeColor: AppColors.card(brightness),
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
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: List<FlSpot>.generate(
                      history.length,
                      (i) => FlSpot(i.toDouble(), history[i].value),
                      growable: false,
                    ),
                    isCurved: true,
                    curveSmoothness: 0.30,
                    preventCurveOverShooting: true,
                    color: lineColor,
                    barWidth: 3.0,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, _, _, _) {
                        final active = spot.x.round() == _selectedIndex;
                        return FlDotCirclePainter(
                          radius: active ? 5.0 : 3.2,
                          color: lineColor,
                          strokeWidth: active ? 2.5 : 1.5,
                          strokeColor: AppColors.secondaryCard(brightness),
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
                  ),
                ],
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

          // Banker takeaway card (concise 2-line insight)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: lineColor.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: lineColor.withValues(alpha: isDark ? 0.28 : 0.18),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.lightbulb_fill,
                      size: 15,
                      color: lineColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'WHAT THIS MEANS FOR BANKERS',
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: lineColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  metric.bankerInsight,
                  style: AppTextStyles.callout(brightness).copyWith(
                    color: AppColors.textPrimary(brightness),
                    height: 1.42,
                  ),
                ),
              ],
            ),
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
                  'Source: ${metric.source} (Mock data · Phase 1)',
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
