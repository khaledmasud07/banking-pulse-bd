import 'package:material_ui/material_ui.dart';

/// Output languages supported by the Gemini AI Summary bottom sheet.
enum AiSummaryLanguage {
  english(code: 'en', label: 'English'),
  bangla(code: 'bn', label: 'বাংলা');

  const AiSummaryLanguage({required this.code, required this.label});

  final String code;
  final String label;
}

/// Strongly typed structured AI summary for a Bangladesh Bank circular.
@immutable
class AiSummaryModel {
  const AiSummaryModel({
    required this.circularId,
    required this.language,
    required this.keyTakeaways,
    required this.affectedParties,
    required this.actionRequired,
    required this.generatedAt,
    this.deadlineText,
    this.isLiveGenerated = false,
  });

  final String circularId;
  final AiSummaryLanguage language;
  final List<String> keyTakeaways;
  final List<String> affectedParties;
  final String actionRequired;
  final String? deadlineText;
  final DateTime generatedAt;
  final bool isLiveGenerated;

  String toShareText(String circularNumber) {
    final buf = StringBuffer()
      ..writeln('$circularNumber — AI Summary (${language.label})')
      ..writeln()
      ..writeln(
        language == AiSummaryLanguage.bangla ? 'মূল বিষয়সমূহ:' : 'Key Takeaways:',
      );
    for (final item in keyTakeaways) {
      buf.writeln('• $item');
    }
    buf
      ..writeln()
      ..writeln(
        language == AiSummaryLanguage.bangla
            ? 'প্রভাবিত পক্ষ: ${affectedParties.join(', ')}'
            : 'Who It Affects: ${affectedParties.join(', ')}',
      )
      ..writeln()
      ..writeln(
        language == AiSummaryLanguage.bangla
            ? 'করণীয়: $actionRequired'
            : 'Action Required: $actionRequired',
      );
    if (deadlineText != null && deadlineText!.isNotEmpty) {
      buf.writeln(
        language == AiSummaryLanguage.bangla
            ? 'সময়সীমা: $deadlineText'
            : 'Deadline: $deadlineText',
      );
    }
    return buf.toString().trim();
  }

  Map<String, dynamic> toJson() => {
        'circularId': circularId,
        'language': language.code,
        'keyTakeaways': keyTakeaways,
        'affectedParties': affectedParties,
        'actionRequired': actionRequired,
        'deadlineText': deadlineText,
        'generatedAt': generatedAt.toIso8601String(),
        'isLiveGenerated': isLiveGenerated,
      };

  factory AiSummaryModel.fromJson(Map<String, dynamic> json) {
    final langCode = json['language'] as String? ?? 'en';
    return AiSummaryModel(
      circularId: json['circularId'] as String,
      language: langCode == 'bn'
          ? AiSummaryLanguage.bangla
          : AiSummaryLanguage.english,
      keyTakeaways: (json['keyTakeaways'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      affectedParties: (json['affectedParties'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      actionRequired: json['actionRequired'] as String? ?? '',
      deadlineText: json['deadlineText'] as String?,
      generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? '') ??
          DateTime.now(),
      isLiveGenerated: json['isLiveGenerated'] as bool? ?? false,
    );
  }
}
