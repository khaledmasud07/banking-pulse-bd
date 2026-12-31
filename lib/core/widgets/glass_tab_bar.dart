import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/navigation_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/haptics.dart';
import 'glass_container.dart';

class _TabItemSpec {
  const _TabItemSpec({
    required this.tab,
    required this.icon,
    required this.activeIcon,
  });

  final AppTab tab;
  final IconData icon;
  final IconData activeIcon;
}

const _tabItems = <_TabItemSpec>[
  _TabItemSpec(
    tab: AppTab.dashboard,
    icon: CupertinoIcons.house,
    activeIcon: CupertinoIcons.house_fill,
  ),
  _TabItemSpec(
    tab: AppTab.circulars,
    icon: CupertinoIcons.doc_text,
    activeIcon: CupertinoIcons.doc_text_fill,
  ),
  _TabItemSpec(
    tab: AppTab.search,
    icon: CupertinoIcons.search,
    activeIcon: CupertinoIcons.search,
  ),
  _TabItemSpec(
    tab: AppTab.news,
    icon: CupertinoIcons.news,
    activeIcon: CupertinoIcons.news_solid,
  ),
  _TabItemSpec(
    tab: AppTab.more,
    icon: CupertinoIcons.square_grid_2x2,
    activeIcon: CupertinoIcons.square_grid_2x2_fill,
  ),
];

/// Floating translucent frosted-glass bottom tab bar inspired by modern iOS.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.pageController,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final PageController? pageController;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final inactive = AppColors.textSecondary(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        bottomPadding > 0 ? bottomPadding + 6 : 14,
      ),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(32),
        blurSigma: 28,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        backgroundColor: isDark
            ? const Color(0xCC1C1C1E)
            : const Color(0xD9FFFFFF),
        borderColor: isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.08),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
            spreadRadius: -4,
          ),
        ],
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / _tabItems.length;

            return Stack(
              children: [
                AnimatedBuilder(
                  animation: pageController ?? const AlwaysStoppedAnimation(0),
                  builder: (context, child) {
                    final hasPage = pageController != null &&
                        pageController!.hasClients &&
                        pageController!.position.hasContentDimensions;
                    final pagePos = hasPage
                        ? (pageController!.page ?? selectedIndex.toDouble())
                            .clamp(0.0, (_tabItems.length - 1).toDouble())
                        : selectedIndex.toDouble();
                    return Positioned(
                      left: itemWidth * pagePos,
                      top: 0,
                      bottom: 0,
                      width: itemWidth,
                      child: child!,
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? accent.withValues(alpha: 0.20)
                          : accent.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: accent.withValues(alpha: isDark ? 0.28 : 0.12),
                        width: 0.8,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(_tabItems.length, (index) {
                    final spec = _tabItems[index];
                    final isSelected = index == selectedIndex;

                    return Expanded(
                      child: Semantics(
                        selected: isSelected,
                        button: true,
                        label: spec.tab.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (index != selectedIndex) {
                              AppHaptics.light();
                              onSelect(index);
                            } else {
                              AppHaptics.selection();
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedScale(
                                  scale: isSelected ? 1.08 : 1.0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutBack,
                                  child: Icon(
                                    isSelected ? spec.activeIcon : spec.icon,
                                    size: 21,
                                    color: isSelected ? accent : inactive,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  spec.tab.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption(brightness)
                                      .copyWith(
                                    fontSize: 10,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected ? accent : inactive,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
