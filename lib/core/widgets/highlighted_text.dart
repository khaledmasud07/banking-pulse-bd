import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Shared query normalizer and tokenizer for Unified Pinpoint Search and
/// keyword highlighting across Circulars and News.
abstract final class SearchQueryHelper {
  static final Map<RegExp, String> _spacedAbbreviations = {
    RegExp(r'\bcm\s+sme\b', caseSensitive: false): 'cmsme',
    RegExp(r'\bsme\s+spd\b', caseSensitive: false): 'smespd',
    RegExp(r'\bbr\s*pd\b', caseSensitive: false): 'brpd',
    RegExp(r'\bfe\s*id\b', caseSensitive: false): 'feid',
    RegExp(r'\bdf\s*im\b', caseSensitive: false): 'dfim',
    RegExp(r'\bbf\s*iu\b', caseSensitive: false): 'bfiu',
    RegExp(r'\bgf\s*et\b', caseSensitive: false): 'gfet',
    RegExp(r'\bc\s+r\s+r\b', caseSensitive: false): 'crr',
    RegExp(r'\bs\s+l\s+r\b', caseSensitive: false): 'slr',
    RegExp(r'\bn\s+p\s+l\b', caseSensitive: false): 'npl',
  };

  /// Splits [rawQuery] into clean, PostgREST-safe tokens while collapsing
  /// common spaced abbreviations (e.g. `"cm sme"` -> `["cmsme"]`).
  static List<String> tokenize(String rawQuery) {
    var normalized = rawQuery.trim();
    if (normalized.isEmpty) return const [];

    for (final entry in _spacedAbbreviations.entries) {
      normalized = normalized.replaceAll(entry.key, entry.value);
    }

    // Strip characters that could break PostgREST `.or(...)` syntax.
    normalized = normalized.replaceAll(RegExp(r'[,()]+'), ' ');

    final seen = <String>{};
    final tokens = <String>[];
    for (final part in normalized.split(RegExp(r'\s+'))) {
      final clean = part.trim();
      if (clean.isEmpty) continue;
      if (seen.add(clean.toLowerCase())) {
        tokens.add(clean);
      }
    }
    return tokens;
  }

  static String normalizePhrase(String rawQuery) {
    return tokenize(rawQuery).join(' ').toLowerCase();
  }
}

/// Renders [text] with any matching [highlightTerms] emphasized in bold + accent
/// tint while preserving overflow, line clamping, and base [style].
class HighlightedText extends StatelessWidget {
  const HighlightedText({
    super.key,
    required this.text,
    required this.style,
    this.highlightTerms = const [],
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.highlightColor,
  });

  final String text;
  final TextStyle style;
  final List<String> highlightTerms;
  final int? maxLines;
  final TextOverflow overflow;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final cleanTerms = highlightTerms
        .map((t) => t.trim())
        .where((t) => t.length >= 2 || RegExp(r'\d').hasMatch(t))
        .toList(growable: false);

    if (cleanTerms.isEmpty || text.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        style: style,
      );
    }

    final pattern = cleanTerms.map(RegExp.escape).join('|');
    final regex = RegExp(pattern, caseSensitive: false);
    final matches = regex.allMatches(text);
    if (matches.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        style: style,
      );
    }

    final brightness = Theme.of(context).brightness;
    final accent = highlightColor ?? AppColors.accent(brightness);
    final highlightStyle = style.copyWith(
      fontWeight: FontWeight.w800,
      color: accent,
      backgroundColor: accent.withValues(
        alpha: brightness == Brightness.dark ? 0.24 : 0.13,
      ),
    );

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(m.start, m.end),
          style: highlightStyle,
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
