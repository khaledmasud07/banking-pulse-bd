import 'package:material_ui/material_ui.dart';

/// Output languages supported by the Gemini AI Summary bottom sheet (`বাংলা | English`).
enum AiSummaryLanguage {
  bangla(code: 'bn', label: 'বাংলা'),
  english(code: 'en', label: 'English');

  const AiSummaryLanguage({required this.code, required this.label});

  final String code;
  final String label;
}

/// Strongly typed banker-grade structured AI summary for a Bangladesh Bank circular.
@immutable
class AiSummaryModel {
  const AiSummaryModel({
    required this.circularId,
    required this.language,
    required this.keyTakeaways,
    required this.affectedParties,
    required this.actionRequired,
    required this.generatedAt,
    this.executiveSummary = '',
    this.practicalImpact = const {},
    this.actionItems = const [],
    this.referencedCirculars = const [],
    this.deadlineText,
    this.isLiveGenerated = false,
  });

  final String circularId;
  final AiSummaryLanguage language;
  final String executiveSummary;
  final List<String> keyTakeaways;
  final Map<String, String> practicalImpact;
  final List<String> affectedParties;
  final String actionRequired;
  final List<String> actionItems;
  final List<String> referencedCirculars;
  final String? deadlineText;
  final DateTime generatedAt;
  final bool isLiveGenerated;

  List<String> get effectiveActionItems =>
      actionItems.isNotEmpty
          ? actionItems
          : (actionRequired.isNotEmpty ? [actionRequired] : const []);

  String toShareText(String circularNumber) {
    final isBn = language == AiSummaryLanguage.bangla;
    final buf = StringBuffer()
      ..writeln('$circularNumber — AI Summary (${language.label})')
      ..writeln();

    if (executiveSummary.isNotEmpty) {
      buf
        ..writeln(isBn ? 'সারসংক্ষেপ:' : 'Executive Summary:')
        ..writeln(executiveSummary)
        ..writeln();
    }

    buf.writeln(isBn ? 'মূল বিষয়সমূহ ও পরিবর্তন:' : 'What Changed:');
    for (final item in keyTakeaways) {
      buf.writeln('• $item');
    }

    if (practicalImpact.isNotEmpty) {
      buf
        ..writeln()
        ..writeln(isBn ? 'ব্যাংক ও শাখায় প্রভাব:' : 'Practical Impact:');
      practicalImpact.forEach((k, v) {
        if (v.trim().isNotEmpty) buf.writeln('- $k: $v');
      });
    }

    buf
      ..writeln()
      ..writeln(
        isBn
            ? 'প্রভাবিত পক্ষ: ${affectedParties.join(', ')}'
            : 'Who It Affects: ${affectedParties.join(', ')}',
      )
      ..writeln()
      ..writeln(isBn ? 'বাধ্যতামূলক করণীয়:' : 'Mandatory Action Items:');
    for (final act in effectiveActionItems) {
      buf.writeln('• $act');
    }

    if (referencedCirculars.isNotEmpty) {
      buf
        ..writeln()
        ..writeln(
          isBn
              ? 'সংশ্লিষ্ট সার্কুলার: ${referencedCirculars.join(', ')}'
              : 'Referenced Circulars: ${referencedCirculars.join(', ')}',
        );
    }

    if (deadlineText != null && deadlineText!.isNotEmpty) {
      buf.writeln(
        isBn ? 'সময়সীমা: $deadlineText' : 'Deadline: $deadlineText',
      );
    }
    return buf.toString().trim();
  }

  Map<String, dynamic> toJson() => {
        'circularId': circularId,
        'language': language.code,
        'executiveSummary': executiveSummary,
        'keyTakeaways': keyTakeaways,
        'practicalImpact': practicalImpact,
        'affectedParties': affectedParties,
        'actionRequired': actionRequired,
        'actionItems': actionItems,
        'referencedCirculars': referencedCirculars,
        'deadlineText': deadlineText,
        'generatedAt': generatedAt.toIso8601String(),
        'isLiveGenerated': isLiveGenerated,
      };

  factory AiSummaryModel.fromJson(Map<String, dynamic> json) {
    final langCode = json['language'] as String? ?? 'en';
    final rawImpact = json['practicalImpact'];
    final impact = <String, String>{};
    if (rawImpact is Map) {
      rawImpact.forEach((k, v) {
        impact[k.toString()] = v.toString();
      });
    }
    return AiSummaryModel(
      circularId: json['circularId'] as String,
      language: langCode == 'bn'
          ? AiSummaryLanguage.bangla
          : AiSummaryLanguage.english,
      executiveSummary: json['executiveSummary'] as String? ?? '',
      keyTakeaways: (json['keyTakeaways'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      practicalImpact: impact,
      affectedParties: (json['affectedParties'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      actionRequired: json['actionRequired'] as String? ?? '',
      actionItems: (json['actionItems'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      referencedCirculars:
          (json['referencedCirculars'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(growable: false),
      deadlineText: json['deadlineText'] as String?,
      generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? '') ??
          DateTime.now(),
      isLiveGenerated: json['isLiveGenerated'] as bool? ?? false,
    );
  }
}
