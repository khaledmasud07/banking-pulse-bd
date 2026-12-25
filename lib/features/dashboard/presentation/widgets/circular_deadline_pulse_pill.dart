import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/navigation_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../circulars/providers/circulars_provider.dart';
import '../../../saved/providers/deadlines_provider.dart';

/// Slim frosted-glass banner pill inside Market Pulse displaying today's
/// circular count and the nearest upcoming compliance deadline.
class CircularDeadlinePulsePill extends ConsumerWidget {
  const CircularDeadlinePulsePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    final circulars = ref.watch(circularsDataProvider);
    final deadlines = ref.watch(deadlineItemsProvider);
    final tracker = ref.watch(deadlineTrackerProvider);

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final recentCutoff = todayStart.subtract(const Duration(days: 3));

    final todayCount = circulars
        .where((c) => !c.issueDate.isBefore(todayStart))
        .length;
    final recentCount = circulars
        .where((c) => !c.issueDate.isBefore(recentCutoff))
        .length;

    final pendingDeadlines = deadlines
        .where(
          (d) =>
              !tracker.completedIds.contains(d.circular.id) &&
              !d.deadlineDate.isBefore(todayStart),
        )
        .toList(growable: false)
      ..sort((a, b) => a.deadlineDate.compareTo(b.deadlineDate));

    final circularLabel = todayCount > 0
        ? '$todayCount New Circular${todayCount == 1 ? '' : 's'} Today'
        : '$recentCount Recent Circular${recentCount == 1 ? '' : 's'}';

    String deadlineLabel;
    if (pendingDeadlines.isEmpty) {
      deadlineLabel = 'No pending deadlines';
    } else {
      final nearest = pendingDeadlines.first;
      final days = nearest.deadlineDate.difference(todayStart).inDays;
      final timePart = days == 0 ? 'today' : 'in ${days}d';
      deadlineLabel =
          '${pendingDeadlines.length} Deadline${pendingDeadlines.length == 1 ? '' : 's'} · nearest $timePart';
    }

    return BouncingTap(
      onTap: () =>
          ref.read(navigationIndexProvider.notifier).selectTab(AppTab.circulars),
      borderRadius: BorderRadius.circular(18),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(18),
        blurSigma: 20,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        backgroundColor: isDark
            ? const Color(0xCC1C1C1E)
            : const Color(0xEBFFFFFF),
        borderColor: emerald.withValues(alpha: isDark ? 0.34 : 0.20),
        shadows: const [],
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: emerald.withValues(alpha: isDark ? 0.24 : 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                CupertinoIcons.bell_circle_fill,
                size: 16,
                color: emerald,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                '$circularLabel · $deadlineLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.subheadline(brightness).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(brightness),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => ref
                  .read(navigationIndexProvider.notifier)
                  .selectTab(AppTab.saved),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Deadlines',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 13,
                      color: accent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
