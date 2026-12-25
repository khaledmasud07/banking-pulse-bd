import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/circulars/models/circular_model.dart';

/// Persisted notification preferences (ON by default for ALL departments).
@immutable
class NotificationPreferences {
  const NotificationPreferences({
    this.alertsEnabled = true,
    this.selectedDepartments = const {},
    this.keywords = const [],
  });

  final bool alertsEnabled;

  /// Empty set means ALL departments are monitored.
  final Set<BbDepartment> selectedDepartments;

  /// Optional keyword watchlist; empty means all topics match.
  final List<String> keywords;

  bool get isAllDepartments => selectedDepartments.isEmpty;

  bool matchesCircular(CircularModel circular) {
    if (!alertsEnabled) return false;
    if (selectedDepartments.isNotEmpty &&
        !selectedDepartments.contains(circular.department)) {
      return false;
    }
    if (keywords.isNotEmpty) {
      final hay = '${circular.circularNumber} ${circular.title} '
              '${circular.summary} ${circular.keywords.join(' ')}'
          .toLowerCase();
      if (!keywords.any((kw) => hay.contains(kw.toLowerCase()))) {
        return false;
      }
    }
    return true;
  }

  NotificationPreferences copyWith({
    bool? alertsEnabled,
    Set<BbDepartment>? selectedDepartments,
    List<String>? keywords,
  }) {
    return NotificationPreferences(
      alertsEnabled: alertsEnabled ?? this.alertsEnabled,
      selectedDepartments: selectedDepartments ?? this.selectedDepartments,
      keywords: keywords ?? this.keywords,
    );
  }
}

class NotificationPreferencesNotifier extends Notifier<NotificationPreferences> {
  static const String _enabledKey = 'notif_alerts_enabled_v1';
  static const String _deptsKey = 'notif_departments_v1';
  static const String _keywordsKey = 'notif_keywords_v1';

  @override
  NotificationPreferences build() {
    Future.microtask(_load);
    return const NotificationPreferences();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_enabledKey) ?? true;
      final deptCodes = prefs.getStringList(_deptsKey) ?? const [];
      final kwRaw = prefs.getString(_keywordsKey);

      final depts = deptCodes
          .map((code) {
            for (final d in BbDepartment.values) {
              if (d.code == code) return d;
            }
            return null;
          })
          .whereType<BbDepartment>()
          .toSet();

      final keywords = kwRaw != null && kwRaw.isNotEmpty
          ? (jsonDecode(kwRaw) as List<dynamic>)
              .map((e) => e.toString())
              .toList(growable: false)
          : const <String>[];

      state = NotificationPreferences(
        alertsEnabled: enabled,
        selectedDepartments: depts,
        keywords: keywords,
      );
    } catch (_) {
      // Keep default ON for all departments.
    }
  }

  Future<void> setAlertsEnabled(bool enabled) async {
    state = state.copyWith(alertsEnabled: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, enabled);
    } catch (_) {}
  }

  Future<void> selectAllDepartments() async {
    state = state.copyWith(selectedDepartments: const {});
    await _persistDepartments(const {});
  }

  Future<void> toggleDepartment(BbDepartment dept) async {
    final next = Set<BbDepartment>.from(state.selectedDepartments);
    if (!next.add(dept)) {
      next.remove(dept);
    }
    state = state.copyWith(selectedDepartments: next);
    await _persistDepartments(next);
  }

  Future<void> _persistDepartments(Set<BbDepartment> depts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _deptsKey,
        depts.map((d) => d.code).toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> addKeyword(String raw) async {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return;
    if (state.keywords.any((k) => k.toLowerCase() == cleaned.toLowerCase())) {
      return;
    }
    final next = [...state.keywords, cleaned];
    state = state.copyWith(keywords: next);
    await _persistKeywords(next);
  }

  Future<void> removeKeyword(String keyword) async {
    final next = state.keywords
        .where((k) => k.toLowerCase() != keyword.toLowerCase())
        .toList(growable: false);
    state = state.copyWith(keywords: next);
    await _persistKeywords(next);
  }

  Future<void> _persistKeywords(List<String> keywords) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keywordsKey, jsonEncode(keywords));
    } catch (_) {}
  }
}

final notificationPreferencesProvider =
    NotifierProvider<NotificationPreferencesNotifier, NotificationPreferences>(
  NotificationPreferencesNotifier.new,
);
