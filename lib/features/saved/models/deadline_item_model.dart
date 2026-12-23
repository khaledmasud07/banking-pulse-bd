import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../circulars/models/circular_model.dart';

/// Semantic urgency bucket for compliance deadline agenda pills.
enum DeadlineUrgency {
  completed,
  overdue,
  dueToday,
  soon,
  upcoming,
}

/// Domain model pairing a circular that has a compliance deadline with
/// locally persisted completion and reminder preferences.
@immutable
class DeadlineItemModel {
  const DeadlineItemModel({
    required this.circular,
    required this.deadlineDate,
    this.isCompleted = false,
    this.reminderEnabled = false,
  });

  final CircularModel circular;
  final DateTime deadlineDate;
  final bool isCompleted;
  final bool reminderEnabled;

  DateTime get normalizedDate =>
      DateTime(deadlineDate.year, deadlineDate.month, deadlineDate.day);

  int daysFrom(DateTime referenceNow) {
    final today = DateTime(
      referenceNow.year,
      referenceNow.month,
      referenceNow.day,
    );
    return normalizedDate.difference(today).inDays;
  }

  DeadlineUrgency urgencyFor(DateTime referenceNow) {
    if (isCompleted) return DeadlineUrgency.completed;
    final days = daysFrom(referenceNow);
    if (days < 0) return DeadlineUrgency.overdue;
    if (days == 0) return DeadlineUrgency.dueToday;
    if (days <= 7) return DeadlineUrgency.soon;
    return DeadlineUrgency.upcoming;
  }

  String urgencyLabelFor(DateTime referenceNow) {
    if (isCompleted) return 'Completed';
    final days = daysFrom(referenceNow);
    if (days < 0) return 'Overdue';
    if (days == 0) return 'Due Today';
    if (days == 1) return 'Tomorrow';
    return 'In $days Days';
  }

  (Color fg, Color bg) badgeColors(Brightness brightness, DateTime referenceNow) {
    final isDark = brightness == Brightness.dark;
    return switch (urgencyFor(referenceNow)) {
      DeadlineUrgency.completed => (
          AppColors.positive(brightness),
          AppColors.positiveFill(brightness),
        ),
      DeadlineUrgency.overdue || DeadlineUrgency.dueToday => (
          AppColors.negative(brightness),
          AppColors.negativeFill(brightness),
        ),
      DeadlineUrgency.soon => (
          isDark ? AppColors.systemOrangeDark : const Color(0xFFB45309),
          (isDark ? AppColors.systemOrangeDark : AppColors.systemOrangeLight)
              .withValues(alpha: isDark ? 0.22 : 0.14),
        ),
      DeadlineUrgency.upcoming => (
          AppColors.accent(brightness),
          AppColors.accent(brightness).withValues(alpha: isDark ? 0.20 : 0.10),
        ),
    };
  }
}
