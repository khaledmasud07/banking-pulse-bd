import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/bookmarks_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/circular_model.dart';

/// Clean iOS rounded card for Bangladesh Bank circular feed and search results.
class CircularCard extends ConsumerWidget {
  const CircularCard({
    super.key,
    required this.circular,
    required this.onTap,
    this.heroTag,
  });

  final CircularModel circular;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);
    final isSaved = ref.watch(
      bookmarksProvider.select((s) => s.isCircularSaved(circular.id)),
    );

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppColors.border(brightness),
            width: 1,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                    spreadRadius: -4,
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Dept badge + Circular No. + Bookmark button
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: deptColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    circular.department.code,
                    style: AppTextStyles.categoryTag(brightness).copyWith(
                      color: deptColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    circular.circularNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: isSaved ? 'Remove bookmark' : 'Bookmark circular',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      AppHaptics.light();
                      final added = ref
                          .read(bookmarksProvider.notifier)
                          .toggleCircular(circular.id);
                      showIosToast(
                        context,
                        message: added
                            ? 'Saved to Bookmarks'
                            : 'Removed from Bookmarks',
                        icon: added
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, anim) =>
                            ScaleTransition(scale: anim, child: child),
                        child: Icon(
                          isSaved
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          key: ValueKey(isSaved),
                          size: 19,
                          color: isSaved
                              ? AppColors.accent(brightness)
                              : AppColors.textTertiary(brightness),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),

            // Title (2-3 lines max)
            if (heroTag != null)
              Hero(
                tag: heroTag!,
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    circular.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.headline(brightness).copyWith(
                      fontSize: 15.5,
                      height: 1.3,
                    ),
                  ),
                ),
              )
            else
              Text(
                circular.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headline(brightness).copyWith(
                  fontSize: 15.5,
                  height: 1.3,
                ),
              ),

            const SizedBox(height: 11),

            // Bottom meta row: Issue date + Deadline pill + Amended/Supersedes tag
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.calendar,
                      size: 12.5,
                      color: AppColors.textTertiary(brightness),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      circular.formattedIssueDate,
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                if (circular.hasDeadline)
                  _StatusPill(
                    icon: CupertinoIcons.clock_fill,
                    label: 'Due ${circular.formattedDeadline!}',
                    fg: AppColors.negative(brightness),
                    bg: AppColors.negativeFill(brightness),
                  ),
                if (circular.status == CircularStatus.amended)
                  _StatusPill(
                    icon: CupertinoIcons.arrow_branch,
                    label: 'Amended',
                    fg: isDark
                        ? AppColors.systemOrangeDark
                        : const Color(0xFFB45309),
                    bg: (isDark
                            ? AppColors.systemOrangeDark
                            : AppColors.systemOrangeLight)
                        .withValues(alpha: isDark ? 0.22 : 0.13),
                  ),
                if (circular.status == CircularStatus.supersedesPrevious)
                  _StatusPill(
                    icon: CupertinoIcons.arrow_2_circlepath,
                    label: 'Supersedes Previous',
                    fg: isDark
                        ? AppColors.systemIndigoDark
                        : AppColors.systemIndigoLight,
                    bg: (isDark
                            ? AppColors.systemIndigoDark
                            : AppColors.systemIndigoLight)
                        .withValues(alpha: isDark ? 0.24 : 0.12),
                  ),
                if (circular.status == CircularStatus.superseded)
                  _StatusPill(
                    icon: CupertinoIcons.exclamationmark_triangle_fill,
                    label: 'Superseded · Obsolete',
                    fg: AppColors.negative(brightness),
                    bg: AppColors.negativeFill(brightness),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    this.icon,
    required this.label,
    required this.fg,
    required this.bg,
  });

  final IconData? icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.caption(brightness).copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
