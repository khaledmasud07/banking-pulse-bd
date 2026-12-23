import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

/// Builds strict iOS Light and True Dark Material/Cupertino hybrid themes.
abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final background = AppColors.background(brightness);
    final card = AppColors.card(brightness);
    final accent = AppColors.accent(brightness);
    final primaryText = AppColors.textPrimary(brightness);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: Colors.white,
      secondary: AppColors.brandEmerald(brightness),
      onSecondary: Colors.white,
      error: AppColors.negative(brightness),
      onError: Colors.white,
      surface: card,
      onSurface: primaryText,
      outline: AppColors.border(brightness),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: card,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      textTheme: AppTextStyles.buildTextTheme(brightness),
      dividerColor: AppColors.border(brightness),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: accent,
        scaffoldBackgroundColor: background,
        barBackgroundColor: AppColors.glass(brightness),
        textTheme: CupertinoTextThemeData(
          primaryColor: accent,
          textStyle: AppTextStyles.body(brightness),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: primaryText,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
