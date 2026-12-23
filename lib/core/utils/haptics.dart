import 'package:flutter/services.dart';

/// Centralized haptic feedback helper aligned with iOS Taptic Engine feel.
abstract final class AppHaptics {
  static void light() {
    HapticFeedback.lightImpact();
  }

  static void selection() {
    HapticFeedback.selectionClick();
  }

  static void medium() {
    HapticFeedback.mediumImpact();
  }
}
