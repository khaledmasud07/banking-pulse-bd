import 'package:material_ui/material_ui.dart';

/// Editorial category tag for banking news briefings.
enum NewsCategory {
  monetaryPolicy(
    label: 'Monetary Policy',
    lightColor: Color(0xFF006A4E),
    darkColor: Color(0xFF1DB97D),
  ),
  forex(
    label: 'Forex',
    lightColor: Color(0xFF007AFF),
    darkColor: Color(0xFF0A84FF),
  ),
  bankingRegulation(
    label: 'Banking Regulation',
    lightColor: Color(0xFF5856D6),
    darkColor: Color(0xFF7D7AFF),
  ),
  payments(
    label: 'Digital Payments',
    lightColor: Color(0xFF00838F),
    darkColor: Color(0xFF64D2FF),
  ),
  creditSme(
    label: 'SME & Credit',
    lightColor: Color(0xFFC2185B),
    darkColor: Color(0xFFFF6482),
  );

  const NewsCategory({
    required this.label,
    required this.lightColor,
    required this.darkColor,
  });

  final String label;
  final Color lightColor;
  final Color darkColor;

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkColor : lightColor;
}

/// Strongly typed in-app banking news article linked to a BB circular.
@immutable
class NewsArticleModel {
  const NewsArticleModel({
    required this.id,
    required this.category,
    required this.headline,
    required this.excerpt,
    required this.source,
    required this.author,
    required this.publishedAt,
    required this.publishTimeLabel,
    required this.readTimeMinutes,
    required this.bodyParagraphs,
    required this.keyTakeaways,
    required this.relatedCircularId,
    required this.keywords,
    this.isFeatured = false,
  });

  final String id;
  final NewsCategory category;
  final String headline;
  final String excerpt;
  final String source;
  final String author;
  final DateTime publishedAt;
  final String publishTimeLabel;
  final int readTimeMinutes;
  final List<String> bodyParagraphs;
  final List<String> keyTakeaways;
  final String relatedCircularId;
  final List<String> keywords;
  final bool isFeatured;

  String get readTimeLabel => '$readTimeMinutes min read';
}
