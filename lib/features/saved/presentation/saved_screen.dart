import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ios_screen_header.dart';
import 'widgets/bookmarks_view.dart';
import 'widgets/deadlines_calendar_view.dart';

enum _SavedSegment { bookmarks, deadlines }

/// Phase 4 Saved Tab combining offline-cached Bookmarks and an automatic
/// Apple Calendar-styled compliance Deadline Tracker.
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  _SavedSegment _segment = _SavedSegment.bookmarks;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;

    return ColoredBox(
      color: AppColors.background(brightness),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              14,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'PERSONAL LIBRARY',
                title: 'Saved',
              ),
            ),
          ),

          // Segmented Control: Bookmarks | Deadlines
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<_SavedSegment>(
                  groupValue: _segment,
                  thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                  backgroundColor: AppColors.neutralFill(brightness),
                  onValueChanged: (value) {
                    if (value == null) return;
                    AppHaptics.light();
                    setState(() => _segment = value);
                  },
                  children: {
                    _SavedSegment.bookmarks: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Bookmarks',
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ),
                    _SavedSegment.deadlines: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Deadlines',
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ),
                  },
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, bottomSpace),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.025),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _segment == _SavedSegment.bookmarks
                    ? const BookmarksView(key: ValueKey('bookmarks'))
                    : const DeadlinesCalendarView(key: ValueKey('deadlines')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
