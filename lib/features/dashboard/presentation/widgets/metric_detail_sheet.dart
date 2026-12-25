import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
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
  int? _selectedSpotIndex;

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
