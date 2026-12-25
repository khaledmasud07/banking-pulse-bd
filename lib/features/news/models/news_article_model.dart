import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_text_styles.dart';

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

/// UI language switcher options for the News tab.
enum NewsLanguageFilter {
  all('All'),
  bangla('বাংলা'),
  english('EN');

  const NewsLanguageFilter(this.label);

  final String label;
}

/// Scrollable category filter chips for the News tab.
enum NewsFilterChip {
  all('All'),
  centralBank('Central Bank'),
  forexLc('Forex & LC'),
  banksNpl('Banks & NPL'),
  macro('Macro'),
  global('Global');

  const NewsFilterChip(this.label);

  final String label;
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
    this.contentMarkdown,
    this.sourceUrl,
    this.imageUrl,
    this.language,
    this.rawCategoryLabel,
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
  final String? contentMarkdown;
  final String? sourceUrl;
  final String? imageUrl;
  final String? language;
  final String? rawCategoryLabel;
  final bool isFeatured;

  String get readTimeLabel => '$readTimeMinutes min read';

  bool get isBangla =>
      language == 'bn' || AppTextStyles.containsBangla('$headline $excerpt');

  bool matchesLanguage(NewsLanguageFilter filter) {
    return switch (filter) {
      NewsLanguageFilter.all => true,
      NewsLanguageFilter.bangla => isBangla,
      NewsLanguageFilter.english => !isBangla,
    };
  }

  bool matchesFilterChip(NewsFilterChip chip) {
    if (chip == NewsFilterChip.all) return true;
    final raw = (rawCategoryLabel ?? '').toLowerCase();
    final text = '$headline $excerpt ${keywords.join(' ')}'.toLowerCase();

    return switch (chip) {
      NewsFilterChip.all => true,
      NewsFilterChip.centralBank =>
        raw.contains('central bank') ||
            category == NewsCategory.monetaryPolicy ||
            text.contains('bangladesh bank') ||
            text.contains('brpd') ||
            text.contains('dos ') ||
            text.contains('বাংলাদেশ ব্যাংক') ||
            text.contains('মুদ্রানীতি'),
      NewsFilterChip.forexLc =>
        raw.contains('forex') ||
            raw.contains('lc') ||
            category == NewsCategory.forex ||
            text.contains('forex') ||
            text.contains('remittance') ||
            text.contains('reserve') ||
            text.contains('lc ') ||
            text.contains('রিজার্ভ') ||
            text.contains('রেমিট্যান্স'),
      NewsFilterChip.banksNpl =>
        raw.contains('banks') ||
            raw.contains('npl') ||
            category == NewsCategory.bankingRegulation ||
            category == NewsCategory.creditSme ||
            category == NewsCategory.payments ||
            text.contains('npl') ||
            text.contains('খেলাপি') ||
            text.contains('provisioning'),
      NewsFilterChip.macro =>
        raw.contains('macro') ||
            text.contains('inflation') ||
            text.contains('gdp') ||
            text.contains('t-bill') ||
            text.contains('yield') ||
            text.contains('মূল্যস্ফীতি'),
      NewsFilterChip.global =>
        raw.contains('global') ||
            text.contains('imf') ||
            text.contains('world bank') ||
            text.contains('bpm6') ||
            text.contains('আইএমএফ'),
    };
  }

  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return headline.toLowerCase().contains(q) ||
        excerpt.toLowerCase().contains(q) ||
        source.toLowerCase().contains(q) ||
        keywords.any((k) => k.toLowerCase().contains(q));
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category.name,
      'headline': headline,
      'excerpt': excerpt,
      'source': source,
      'author': author,
      'publishedAt': publishedAt.toIso8601String(),
      'publishTimeLabel': publishTimeLabel,
      'readTimeMinutes': readTimeMinutes,
      'bodyParagraphs': bodyParagraphs,
      'keyTakeaways': keyTakeaways,
      'relatedCircularId': relatedCircularId,
      'keywords': keywords,
      'contentMarkdown': contentMarkdown,
      'sourceUrl': sourceUrl,
      'imageUrl': imageUrl,
      'language': language ?? (isBangla ? 'bn' : 'en'),
      'rawCategoryLabel': rawCategoryLabel,
      'isFeatured': isFeatured,
    };
  }

  factory NewsArticleModel.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? '';
    final cat = NewsCategory.values.firstWhere(
      (c) => c.name == catName,
      orElse: () => NewsCategory.bankingRegulation,
    );
    return NewsArticleModel(
      id: json['id'] as String? ?? '',
      category: cat,
      headline: json['headline'] as String? ?? '',
      excerpt: json['excerpt'] as String? ?? '',
      source: json['source'] as String? ?? 'Bangladesh Banking Desk',
      author: json['author'] as String? ?? 'Editorial Desk',
      publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? '') ??
          DateTime.now(),
      publishTimeLabel: json['publishTimeLabel'] as String? ?? 'Recent',
      readTimeMinutes: (json['readTimeMinutes'] as int?) ?? 3,
      bodyParagraphs: ((json['bodyParagraphs'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      keyTakeaways: ((json['keyTakeaways'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      relatedCircularId: json['relatedCircularId'] as String? ?? '',
      keywords: ((json['keywords'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      contentMarkdown: json['contentMarkdown'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      imageUrl: json['imageUrl'] as String?,
      language: json['language'] as String?,
      rawCategoryLabel: json['rawCategoryLabel'] as String?,
      isFeatured: json['isFeatured'] as bool? ?? false,
    );
  }
}
