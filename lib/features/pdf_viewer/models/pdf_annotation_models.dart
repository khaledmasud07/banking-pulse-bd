import 'package:material_ui/material_ui.dart';

/// iOS-style highlighter color palette supported inside the PDF Viewer.
enum HighlightPaletteColor {
  yellow(
    label: 'Yellow',
    swatch: Color(0xFFFFD60A),
    overlay: Color(0x66FFD60A),
  ),
  green(
    label: 'Green',
    swatch: Color(0xFF34C759),
    overlay: Color(0x5934C759),
  ),
  blue(
    label: 'Blue',
    swatch: Color(0xFF0A84FF),
    overlay: Color(0x590A84FF),
  ),
  pink(
    label: 'Pink',
    swatch: Color(0xFFFF375F),
    overlay: Color(0x59FF375F),
  );

  const HighlightPaletteColor({
    required this.label,
    required this.swatch,
    required this.overlay,
  });

  final String label;
  final Color swatch;
  final Color overlay;

  static HighlightPaletteColor fromName(String? raw) {
    for (final c in values) {
      if (c.name == raw) return c;
    }
    return HighlightPaletteColor.yellow;
  }
}

/// Strongly typed PDF text highlight annotation persisted per circular.
@immutable
class PdfHighlightModel {
  const PdfHighlightModel({
    required this.id,
    required this.circularId,
    required this.pageNumber,
    required this.snippet,
    required this.color,
    required this.createdAt,
    this.note,
  });

  final String id;
  final String circularId;
  final int pageNumber;
  final String snippet;
  final HighlightPaletteColor color;
  final DateTime createdAt;
  final String? note;

  PdfHighlightModel copyWith({String? note}) {
    return PdfHighlightModel(
      id: id,
      circularId: circularId,
      pageNumber: pageNumber,
      snippet: snippet,
      color: color,
      createdAt: createdAt,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'circularId': circularId,
        'pageNumber': pageNumber,
        'snippet': snippet,
        'color': color.name,
        'createdAt': createdAt.toIso8601String(),
        'note': note,
      };

  factory PdfHighlightModel.fromJson(Map<String, dynamic> json) {
    return PdfHighlightModel(
      id: json['id'] as String,
      circularId: json['circularId'] as String,
      pageNumber: json['pageNumber'] as int,
      snippet: json['snippet'] as String,
      color: HighlightPaletteColor.fromName(json['color'] as String?),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      note: json['note'] as String?,
    );
  }
}

/// Strongly typed personal note pinned to a page or attached to a highlight.
@immutable
class PdfNoteModel {
  const PdfNoteModel({
    required this.id,
    required this.circularId,
    required this.pageNumber,
    required this.content,
    required this.createdAt,
    this.color = HighlightPaletteColor.blue,
    this.linkedHighlightId,
  });

  final String id;
  final String circularId;
  final int pageNumber;
  final String content;
  final DateTime createdAt;
  final HighlightPaletteColor color;
  final String? linkedHighlightId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'circularId': circularId,
        'pageNumber': pageNumber,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'color': color.name,
        'linkedHighlightId': linkedHighlightId,
      };

  factory PdfNoteModel.fromJson(Map<String, dynamic> json) {
    return PdfNoteModel(
      id: json['id'] as String,
      circularId: json['circularId'] as String,
      pageNumber: json['pageNumber'] as int,
      content: json['content'] as String,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      color: HighlightPaletteColor.fromName(json['color'] as String?),
      linkedHighlightId: json['linkedHighlightId'] as String?,
    );
  }
}
