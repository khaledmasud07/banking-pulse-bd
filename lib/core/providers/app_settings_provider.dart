import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    this.blockWebViewAds = true,
  });

  final ThemeMode themeMode;
  final AppFontScale fontScale;
  final bool blockWebViewAds;

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppFontScale? fontScale,
    bool? blockWebViewAds,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      fontScale: fontScale ?? this.fontScale,
      blockWebViewAds: blockWebViewAds ?? this.blockWebViewAds,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  static const String _adBlockerPrefsKey = 'webview_ad_blocker_enabled_v1';
  bool _userModifiedAdBlocker = false;

  @override
  AppSettingsState build() {
    Future.microtask(_loadPersistedPreferences);
    return const AppSettingsState(
      themeMode: ThemeMode.light,
      fontScale: AppFontScale.standard,
      blockWebViewAds: true,
    );
  }

  Future<void> _loadPersistedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedAdBlock = prefs.getBool(_adBlockerPrefsKey);
      if (savedAdBlock != null && !_userModifiedAdBlocker) {
        state = state.copyWith(blockWebViewAds: savedAdBlock);
      }
    } catch (_) {
      // Fall back to default ON if SharedPreferences is unavailable.
    }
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

  Future<void> setWebViewAdBlocker({required bool enabled}) async {
    _userModifiedAdBlocker = true;
    state = state.copyWith(blockWebViewAds: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adBlockerPrefsKey, enabled);
    } catch (_) {
      // Ignore storage failures in test/restricted environments.
    }
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);
