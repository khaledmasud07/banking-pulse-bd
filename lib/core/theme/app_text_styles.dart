import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// iOS HIG-aligned typography scale using Inter (visually close to SF Pro)
/// with tabular figures for financial metrics.
abstract final class AppTextStyles {
  static final RegExp _bengaliPattern = RegExp(r'[\u0980-\u09FF]');

  static bool containsBangla(String text) => _bengaliPattern.hasMatch(text);

  static String? get _banglaFontFamily => GoogleFonts.notoSansBengali().fontFamily;

  static TextStyle _base({
    required double size,
    required FontWeight weight,
    required Color color,
    double letterSpacing = -0.2,
    double? height,
    bool tabular = false,
  }) {
    final fallback = <String>[
      if (_banglaFontFamily != null) _banglaFontFamily!,
    ];
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    ).copyWith(fontFamilyFallback: fallback);
  }

  static TextStyle largeTitle(Brightness b) => _base(
        size: 32,
        weight: FontWeight.w700,
        color: AppColors.textPrimary(b),
        letterSpacing: -0.9,
        height: 1.12,
      );

  static TextStyle title1(Brightness b) => _base(
        size: 24,
        weight: FontWeight.w700,
        color: AppColors.textPrimary(b),
        letterSpacing: -0.6,
        height: 1.18,
      );

  static TextStyle title2(Brightness b) => _base(
        size: 20,
        weight: FontWeight.w700,
        color: AppColors.textPrimary(b),
        letterSpacing: -0.45,
        height: 1.22,
      );

  static TextStyle headline(Brightness b) => _base(
        size: 16,
        weight: FontWeight.w600,
        color: AppColors.textPrimary(b),
        letterSpacing: -0.3,
        height: 1.28,
      );

  static TextStyle body(Brightness b) => _base(
        size: 15,
        weight: FontWeight.w400,
        color: AppColors.textPrimary(b),
        letterSpacing: -0.15,
        height: 1.4,
      );

  static TextStyle callout(Brightness b) => _base(
        size: 14,
        weight: FontWeight.w500,
        color: AppColors.textSecondary(b),
        letterSpacing: -0.15,
        height: 1.35,
      );

  static TextStyle subheadline(Brightness b) => _base(
        size: 13,
        weight: FontWeight.w500,
        color: AppColors.textSecondary(b),
        letterSpacing: -0.1,
        height: 1.3,
      );

  static TextStyle caption(Brightness b) => _base(
        size: 11.5,
        weight: FontWeight.w500,
        color: AppColors.textTertiary(b),
        letterSpacing: 0.05,
        height: 1.2,
      );

  static TextStyle categoryTag(Brightness b) => _base(
        size: 10,
        weight: FontWeight.w700,
        color: AppColors.textTertiary(b),
        letterSpacing: 0.65,
        height: 1.1,
      );

  static TextStyle metricHero(Brightness b, {bool large = false}) => _base(
        size: large ? 34 : 23,
        weight: FontWeight.w700,
        color: AppColors.textPrimary(b),
        letterSpacing: large ? -1.0 : -0.7,
        height: 1.1,
        tabular: true,
      );

  static TextStyle delta(Color color) => _base(
        size: 11.5,
        weight: FontWeight.w700,
        color: color,
        letterSpacing: -0.1,
        height: 1.0,
        tabular: true,
      );

  static TextTheme buildTextTheme(Brightness b) {
    return TextTheme(
      displayLarge: largeTitle(b),
      headlineMedium: title1(b),
      titleLarge: title2(b),
      titleMedium: headline(b),
      bodyLarge: body(b),
      bodyMedium: callout(b),
      labelLarge: headline(b),
      labelMedium: subheadline(b),
      labelSmall: caption(b),
    );
  }
}
