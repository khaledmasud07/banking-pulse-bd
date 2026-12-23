import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/repositories_provider.dart';
import '../../circulars/providers/circulars_provider.dart';
import '../models/deadline_item_model.dart';

@immutable
class DeadlineTrackerState {
  const DeadlineTrackerState({
    this.completedIds = const {},
    this.reminderIds = const {'brpd_14_2026'},
    this.isLoaded = false,
  });

  final Set<String> completedIds;
  final Set<String> reminderIds;
  final bool isLoaded;

  DeadlineTrackerState copyWith({
    Set<String>? completedIds,
    Set<String>? reminderIds,
    bool? isLoaded,
  }) {
    return DeadlineTrackerState(
      completedIds: completedIds ?? this.completedIds,
      reminderIds: reminderIds ?? this.reminderIds,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class DeadlineTrackerNotifier extends Notifier<DeadlineTrackerState> {
  static const String _completedKey = 'deadlines_completed_v1';
  static const String _remindersKey = 'deadlines_reminders_v1';

  @override
  DeadlineTrackerState build() {
    Future.microtask(load);
    return const DeadlineTrackerState();
  }

  Future<void> load() async {
    if (state.isLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    final rawCompleted = prefs.getString(_completedKey);
    final rawReminders = prefs.getString(_remindersKey);

    Set<String> decodeSet(String? raw, Set<String> fallback) {
      if (raw == null || raw.isEmpty) return fallback;
      try {
        return (jsonDecode(raw) as List<dynamic>)
            .map((e) => e.toString())
            .toSet();
      } catch (_) {
        return fallback;
      }
    }

    state = DeadlineTrackerState(
      completedIds: decodeSet(rawCompleted, const {}),
      reminderIds: decodeSet(rawReminders, const {'brpd_14_2026'}),
      isLoaded: true,
    );
  }

  Future<void> _persist(DeadlineTrackerState next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _completedKey,
      jsonEncode(next.completedIds.toList()),
    );
    await prefs.setString(
      _remindersKey,
      jsonEncode(next.reminderIds.toList()),
    );
  }

  /// Toggles completion status for [circularId] and returns the new value.
  Future<bool> toggleCompleted(String circularId) async {
    final nextSet = Set<String>.from(state.completedIds);
    final isNowCompleted = nextSet.add(circularId);
    if (!isNowCompleted) nextSet.remove(circularId);

    final next = state.copyWith(completedIds: nextSet, isLoaded: true);
    state = next;
    await _persist(next);
    await ref.read(userSyncRepositoryProvider).syncDeadlineStatus(
          circularId: circularId,
          isCompleted: isNowCompleted,
          reminderEnabled: next.reminderIds.contains(circularId),
        );
    return isNowCompleted;
  }

  /// Toggles 1-day-before reminder for [circularId] and returns the new value.
  Future<bool> toggleReminder(String circularId) async {
    final nextSet = Set<String>.from(state.reminderIds);
    final isNowEnabled = nextSet.add(circularId);
    if (!isNowEnabled) nextSet.remove(circularId);

    final next = state.copyWith(reminderIds: nextSet, isLoaded: true);
    state = next;
    await _persist(next);
    await ref.read(userSyncRepositoryProvider).syncDeadlineStatus(
          circularId: circularId,
          isCompleted: next.completedIds.contains(circularId),
          reminderEnabled: isNowEnabled,
        );
    return isNowEnabled;
  }
}

final deadlineTrackerProvider =
    NotifierProvider<DeadlineTrackerNotifier, DeadlineTrackerState>(
  DeadlineTrackerNotifier.new,
);

/// Automatically extracts every circular with a `complianceDeadline` sorted
/// chronologically with persisted completion and reminder states.
final deadlineItemsProvider = Provider<List<DeadlineItemModel>>((ref) {
  final tracker = ref.watch(deadlineTrackerProvider);
  final circulars = ref.watch(circularsDataProvider);
  final items = circulars
      .where((c) => c.hasDeadline)
      .map(
        (c) => DeadlineItemModel(
          circular: c,
          deadlineDate: c.complianceDeadline!,
          isCompleted: tracker.completedIds.contains(c.id),
          reminderEnabled: tracker.reminderIds.contains(c.id),
        ),
      )
      .toList()
    ..sort((a, b) => a.deadlineDate.compareTo(b.deadlineDate));
  return items;
});
