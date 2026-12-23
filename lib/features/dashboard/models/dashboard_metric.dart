import 'package:material_ui/material_ui.dart';

/// Dashboard sections for grouping Bangladesh Bank macro and sector indicators.
enum DashboardSection {
  monetaryRates(
    title: 'Monetary & Rates',
    subtitle: 'Policy stance & money market liquidity',
  ),
  forexExternal(
    title: 'Forex & External',
    subtitle: 'FX stability, reserves & remittances',
  ),
  sectorHealth(
    title: 'Sector Health & Macro',
    subtitle: 'Inflation, asset quality & prudential ratios',
  );

  const DashboardSection({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

/// Direction of change for the metric delta arrow.
enum DeltaDirection { up, down, flat }

/// Economic sentiment of the delta for bankers (drives green/red/neutral tint).
enum DeltaSentiment { positive, negative, neutral }

/// A single historical observation shown in the 6-month interactive chart.
class MonthlyDataPoint {
  const MonthlyDataPoint({required this.label, required this.value});

  final String label;
  final double value;
}

/// Domain model for a single Bento dashboard metric card.
class DashboardMetric {
  const DashboardMetric({
    required this.id,
    required this.section,
    required this.title,
    required this.shortTitle,
    required this.categoryTag,
    required this.value,
    required this.deltaText,
    required this.deltaDirection,
    required this.deltaSentiment,
    required this.lastUpdated,
    required this.sparklinePoints,
    required this.sixMonthHistory,
    required this.bankerInsight,
    required this.source,
    required this.valuePrefix,
    required this.valueSuffix,
    required this.decimals,
    required this.accentIcon,
    this.isWide = false,
  });

  final String id;
  final DashboardSection section;
  final String title;
  final String shortTitle;
  final String categoryTag;
  final String value;
  final String deltaText;
  final DeltaDirection deltaDirection;
  final DeltaSentiment deltaSentiment;
  final String lastUpdated;
  final List<double> sparklinePoints;
  final List<MonthlyDataPoint> sixMonthHistory;
  final String bankerInsight;
  final String source;
  final String valuePrefix;
  final String valueSuffix;
  final int decimals;
  final IconData accentIcon;

  /// When true, the card spans full row width inside the Bento grid.
  final bool isWide;

  String formatNumeric(double raw) {
    return '$valuePrefix${raw.toStringAsFixed(decimals)}$valueSuffix';
  }
}
