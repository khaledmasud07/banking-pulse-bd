import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Safe bootstrap wrapper around `Supabase.initialize`.
///
/// Pass credentials at run/build time:
/// ```bash
/// flutter run \
///   --dart-define=SUPABASE_URL=https://your-project.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=your-anon-key
/// ```
/// When either variable is missing, the app stays 100% runnable on local mocks.
abstract final class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool _initialized = false;

  static bool get isConfigured =>
      url.trim().isNotEmpty && anonKey.trim().isNotEmpty;

  static bool get isReady => _initialized;

  static SupabaseClient? get clientOrNull {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<void> initialize() async {
    if (_initialized || !isConfigured) return;
    try {
      await Supabase.initialize(
        url: url.trim(),
        publishableKey: anonKey.trim(),
      );
      _initialized = true;
    } catch (error) {
      debugPrint('Supabase init skipped (falling back to mock data): $error');
      _initialized = false;
    }
  }
}
