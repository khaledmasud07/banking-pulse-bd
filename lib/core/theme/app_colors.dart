import 'package:material_ui/material_ui.dart';

/// Strict Apple HIG-inspired color tokens for Light and True Dark modes.
abstract final class AppColors {
  // Backgrounds
  static const Color lightBackground = Color(0xFFF2F2F7);
  static const Color darkBackground = Color(0xFF000000);

  // Elevated Surfaces / Cards
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color darkCard = Color(0xFF1C1C1E);

  static const Color lightSecondaryCard = Color(0xFFF9F9FB);
  static const Color darkSecondaryCard = Color(0xFF2C2C2E);

  // Glass / Frost tints
  static const Color lightGlass = Color(0xCCF7F7FA);
  static const Color darkGlass = Color(0xCC161618);

  // Subtle 1px borders / hairlines
  static const Color lightBorder = Color(0x14000000);
  static const Color darkBorder = Color(0x24FFFFFF);

  // Text hierarchy
  static const Color lightTextPrimary = Color(0xFF000000);
  static const Color lightTextSecondary = Color(0xFF6C6C70);
  static const Color lightTextTertiary = Color(0xFF8E8E93);

  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFAEAEB2);
  static const Color darkTextTertiary = Color(0xFF8E8E93);

  // Brand / iOS System Accents
  static const Color systemBlueLight = Color(0xFF007AFF);
  static const Color systemBlueDark = Color(0xFF0A84FF);

  static const Color systemGreenLight = Color(0xFF248A3D);
  static const Color systemGreenDark = Color(0xFF30D158);
  static const Color systemGreenFillLight = Color(0x1A34C759);
  static const Color systemGreenFillDark = Color(0x2930D158);

  static const Color systemRedLight = Color(0xFFD70015);
  static const Color systemRedDark = Color(0xFFFF453A);
  static const Color systemRedFillLight = Color(0x1AFF3B30);
  static const Color systemRedFillDark = Color(0x29FF453A);

  static const Color systemOrangeLight = Color(0xFFFF9500);
  static const Color systemOrangeDark = Color(0xFFFF9F0A);

  static const Color systemIndigoLight = Color(0xFF5856D6);
  static const Color systemIndigoDark = Color(0xFF5E5CE6);

  static const Color systemTealLight = Color(0xFF00838F);
  static const Color systemTealDark = Color(0xFF64D2FF);

  static const Color systemGrayFillLight = Color(0x17787880);
  static const Color systemGrayFillDark = Color(0x3D787880);

  // Bangladesh Bank subtle emerald accent for brand touches
  static const Color bbEmerald = Color(0xFF006A4E);
  static const Color bbEmeraldDark = Color(0xFF1DB97D);

  static Color background(Brightness b) =>
      b == Brightness.dark ? darkBackground : lightBackground;

  static Color card(Brightness b) =>
      b == Brightness.dark ? darkCard : lightCard;

  static Color secondaryCard(Brightness b) =>
      b == Brightness.dark ? darkSecondaryCard : lightSecondaryCard;

  static Color glass(Brightness b) =>
      b == Brightness.dark ? darkGlass : lightGlass;

  static Color border(Brightness b) =>
      b == Brightness.dark ? darkBorder : lightBorder;

  static Color textPrimary(Brightness b) =>
      b == Brightness.dark ? darkTextPrimary : lightTextPrimary;

  static Color textSecondary(Brightness b) =>
      b == Brightness.dark ? darkTextSecondary : lightTextSecondary;

  static Color textTertiary(Brightness b) =>
      b == Brightness.dark ? darkTextTertiary : lightTextTertiary;

  static Color accent(Brightness b) =>
      b == Brightness.dark ? systemBlueDark : systemBlueLight;

  static Color positive(Brightness b) =>
      b == Brightness.dark ? systemGreenDark : systemGreenLight;

  static Color positiveFill(Brightness b) =>
      b == Brightness.dark ? systemGreenFillDark : systemGreenFillLight;

  static Color negative(Brightness b) =>
      b == Brightness.dark ? systemRedDark : systemRedLight;

  static Color negativeFill(Brightness b) =>
      b == Brightness.dark ? systemRedFillDark : systemRedFillLight;

  static Color neutralFill(Brightness b) =>
      b == Brightness.dark ? systemGrayFillDark : systemGrayFillLight;

  static Color warning(Brightness b) =>
      b == Brightness.dark ? systemOrangeDark : systemOrangeLight;

  static Color brandEmerald(Brightness b) =>
      b == Brightness.dark ? bbEmeraldDark : bbEmerald;
}
