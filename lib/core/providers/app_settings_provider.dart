import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User-selectable dynamic text scaling presets.
enum AppFontScale {
  small(label: 'Small', shortLabel: 'A-', factor: 0.90),
  standard(label: 'Default', shortLabel: 'A', factor: 1.00),
  large(label: 'Large', shortLabel: 'A+', factor: 1.14);

  const AppFontScale({
    required this.label,
    required this.shortLabel,
    required this.factor,
  });

  final String label;
  final String shortLabel;
  final double factor;
}

/// Global app appearance state managed via Riverpod.
@immutable
class AppSettingsState {
  const AppSettingsState({
    this.themeMode = ThemeMode.system,
    this.fontScale = AppFontScale.standard,
  });

  final ThemeMode themeMode;
  final AppFontScale fontScale;

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppFontScale? fontScale,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      fontScale: fontScale ?? this.fontScale,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() {
    return const AppSettingsState(
      themeMode: ThemeMode.light,
      fontScale: AppFontScale.standard,
    );
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
  }

  void toggleDarkMode({required bool isDark}) {
    state = state.copyWith(
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
    );
  }

  void setFontScale(AppFontScale scale) {
    state = state.copyWith(fontScale: scale);
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);
