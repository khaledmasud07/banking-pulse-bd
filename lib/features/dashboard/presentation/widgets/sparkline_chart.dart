import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Smooth mini sparkline rendered via fl_chart for Bento dashboard cards.
class SparklineChart extends StatelessWidget {
  const SparklineChart({
    super.key,
    required this.points,
    required this.lineColor,
    this.height = 38,
    this.strokeWidth = 2.0,
  });

  final List<double> points;
  final Color lineColor;
  final double height;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return SizedBox(height: height);
    }

    final minVal = points.reduce(math.min);
    final maxVal = points.reduce(math.max);
    final span = maxVal - minVal;
    final padding = span == 0 ? 1.0 : span * 0.22;

    final spots = List<FlSpot>.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), points[i]),
      growable: false,
    );

    return SizedBox(
      height: height,
      child: IgnorePointer(
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: (points.length - 1).toDouble(),
            minY: minVal - padding,
            maxY: maxVal + padding,
            gridData: const FlGridData(show: false),
            titlesData: const FlTitlesData(show: false),
            borderData: FlBorderData(show: false),
            lineTouchData: const LineTouchData(enabled: false),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.34,
                preventCurveOverShooting: true,
                color: lineColor,
                barWidth: strokeWidth,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, _) => spot.x == spots.last.x,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 3.0,
                    color: lineColor,
                    strokeWidth: 1.5,
                    strokeColor: lineColor.withValues(alpha: 0.28),
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      lineColor.withValues(alpha: 0.30),
                      lineColor.withValues(alpha: 0.08),
                      lineColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }
}
