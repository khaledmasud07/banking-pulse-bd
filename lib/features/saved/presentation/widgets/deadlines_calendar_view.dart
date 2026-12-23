import 'package:cupertino_ui/cupertino_ui.dart';
// table_calendar internally builds legacy Material InkWell buttons.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../../circulars/presentation/circular_detail_screen.dart';
import '../../models/deadline_item_model.dart';
import '../../providers/deadlines_provider.dart';

/// Apple Calendar-styled Automatic Deadline Tracker powered by `table_calendar`.
class DeadlinesCalendarView extends ConsumerStatefulWidget {
  const DeadlinesCalendarView({super.key});

  @override
  ConsumerState<DeadlinesCalendarView> createState() =>
      _DeadlinesCalendarViewState();
}

class _DeadlinesCalendarViewState extends ConsumerState<DeadlinesCalendarView> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedDay = DateTime(now.year, now.month, now.day);
  }

  List<DeadlineItemModel> _eventsForDay(
    DateTime day,
    List<DeadlineItemModel> all,
  ) {
    return all.where((item) => isSameDay(item.deadlineDate, day)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final now = DateTime.now();
    final allDeadlines = ref.watch(deadlineItemsProvider);

    final agendaItems = _selectedDay == null
        ? allDeadlines
        : allDeadlines
            .where((item) => isSameDay(item.deadlineDate, _selectedDay))
            .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Apple Calendar-styled card
        Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
          decoration: BoxDecoration(
            color: AppColors.card(brightness),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.border(brightness), width: 1),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                      spreadRadius: -4,
                    ),
                  ],
          ),
          child: legacy.Material(
            color: Colors.transparent,
            child: TableCalendar<DeadlineItemModel>(
            firstDay: DateTime(2025, 1, 1),
            lastDay: DateTime(2028, 12, 31),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) =>
                _selectedDay != null && isSameDay(_selectedDay, day),
            eventLoader: (day) => _eventsForDay(day, allDeadlines),
            startingDayOfWeek: StartingDayOfWeek.sunday,
            rowHeight: 42,
            onDaySelected: (selected, focused) {
              AppHaptics.light();
              setState(() {
                if (_selectedDay != null && isSameDay(_selectedDay, selected)) {
                  _selectedDay = null;
                } else {
                  _selectedDay = selected;
                }
                _focusedDay = focused;
              });
            },
            onPageChanged: (focused) {
              _focusedDay = focused;
            },
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: AppTextStyles.headline(brightness),
              leftChevronIcon: Icon(
                CupertinoIcons.chevron_left,
                size: 18,
                color: accent,
              ),
              rightChevronIcon: Icon(
                CupertinoIcons.chevron_right,
                size: 18,
                color: accent,
              ),
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: AppTextStyles.caption(brightness).copyWith(
                fontWeight: FontWeight.w600,
              ),
              weekendStyle: AppTextStyles.caption(brightness).copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.negative(brightness),
              ),
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              defaultTextStyle: AppTextStyles.subheadline(brightness).copyWith(
                color: AppColors.textPrimary(brightness),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              weekendTextStyle: AppTextStyles.subheadline(brightness).copyWith(
                color: AppColors.textSecondary(brightness),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              todayDecoration: BoxDecoration(
                color: AppColors.negative(brightness).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              todayTextStyle: AppTextStyles.subheadline(brightness).copyWith(
                color: AppColors.negative(brightness),
                fontWeight: FontWeight.w700,
              ),
              selectedDecoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: AppTextStyles.subheadline(brightness).copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              markerDecoration: BoxDecoration(
                color: AppColors.negative(brightness),
                shape: BoxShape.circle,
              ),
              markerSize: 5.5,
              markersMaxCount: 3,
              markersAnchor: 0.88,
            ),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                if (events.isEmpty) return null;
                return Positioned(
                  bottom: 5,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: events.take(3).map((e) {
                      final (fg, _) = e.badgeColors(brightness, now);
                      return Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: fg,
                          shape: BoxShape.circle,
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Agenda header
        Row(
          children: [
            Expanded(
              child: Text(
                _selectedDay == null
                    ? 'UPCOMING DEADLINES (${agendaItems.length})'
                    : 'DEADLINES ON SELECTED DATE (${agendaItems.length})',
                style: AppTextStyles.categoryTag(brightness),
              ),
            ),
            if (_selectedDay != null)
              GestureDetector(
                onTap: () {
                  AppHaptics.selection();
                  setState(() => _selectedDay = null);
                },
                child: Text(
                  'Show all',
                  style: AppTextStyles.caption(brightness).copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        if (agendaItems.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border(brightness), width: 1),
            ),
            child: Text(
              'No compliance deadlines on this date.',
              textAlign: TextAlign.center,
              style: AppTextStyles.callout(brightness),
            ),
          )
        else
          for (int i = 0; i < agendaItems.length; i++) ...[
            _DeadlineAgendaCard(
              item: agendaItems[i],
              referenceNow: now,
            ),
            if (i < agendaItems.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _DeadlineAgendaCard extends ConsumerWidget {
  const _DeadlineAgendaCard({
    required this.item,
    required this.referenceNow,
  });

  final DeadlineItemModel item;
  final DateTime referenceNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final (urgencyFg, urgencyBg) = item.badgeColors(brightness, referenceNow);
    final urgencyLabel = item.urgencyLabelFor(referenceNow);
    final deptColor = item.circular.department.colorFor(brightness);
    final accent = AppColors.accent(brightness);

    return BouncingTap(
      onTap: () => pushCircularDetail(context, item.circular),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border(brightness), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Completed checkbox toggle
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () async {
                    AppHaptics.light();
                    final done = await ref
                        .read(deadlineTrackerProvider.notifier)
                        .toggleCompleted(item.circular.id);
                    if (!context.mounted) return;
                    showIosToast(
                      context,
                      message: done
                          ? 'Deadline marked Completed'
                          : 'Deadline reopened',
                      icon: done
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10, top: 2),
                    child: Icon(
                      item.isCompleted
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      size: 22,
                      color: item.isCompleted
                          ? AppColors.positive(brightness)
                          : AppColors.textTertiary(brightness),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${item.circular.department.code} · ${item.circular.circularNumber}',
                            style: AppTextStyles.caption(brightness).copyWith(
                              color: deptColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7.5,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: urgencyBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              urgencyLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: urgencyFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.circular.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headline(brightness).copyWith(
                          fontSize: 14.5,
                          decoration: item.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: item.isCompleted
                              ? AppColors.textTertiary(brightness)
                              : AppColors.textPrimary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  CupertinoIcons.calendar,
                  size: 13,
                  color: AppColors.textTertiary(brightness),
                ),
                const SizedBox(width: 5),
                Text(
                  'Due ${item.circular.formattedDeadline!}',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                // "Set Reminder" button (1 day before deadline)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () async {
                    AppHaptics.light();
                    final enabled = await ref
                        .read(deadlineTrackerProvider.notifier)
                        .toggleReminder(item.circular.id);
                    if (!context.mounted) return;
                    showIosToast(
                      context,
                      message: enabled
                          ? 'Reminder set (1 day before due date)'
                          : 'Reminder turned off',
                      icon: enabled
                          ? CupertinoIcons.bell_fill
                          : CupertinoIcons.bell_slash,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: item.reminderEnabled
                          ? accent.withValues(alpha: 0.14)
                          : AppColors.neutralFill(brightness),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.reminderEnabled
                              ? CupertinoIcons.bell_fill
                              : CupertinoIcons.bell,
                          size: 12,
                          color: item.reminderEnabled
                              ? accent
                              : AppColors.textSecondary(brightness),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item.reminderEnabled ? 'Reminder On' : 'Set Reminder',
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: item.reminderEnabled
                                ? accent
                                : AppColors.textSecondary(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
