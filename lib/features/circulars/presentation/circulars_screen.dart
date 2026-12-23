import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../models/circular_model.dart';
import '../providers/circulars_provider.dart';
import 'circular_detail_screen.dart';
import 'widgets/circular_card.dart';

/// Phase 2 Circulars Tab with scrollable department filter bar and live feed.
class CircularsScreen extends ConsumerWidget {
  const CircularsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final selectedDept = ref.watch(selectedDepartmentProvider);
    final circulars = ref.watch(filteredCircularsProvider);
    final accent = AppColors.accent(brightness);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;

    final chipOptions = <BbDepartment?>[null, ...BbDepartment.values];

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
              12,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'BANGLADESH BANK',
                title: 'Circulars',
              ),
            ),
          ),

          // Scrollable Department Filter Pill Bar
          SliverToBoxAdapter(
            child: SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: chipOptions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final dept = chipOptions[index];
                  final isSelected = dept == selectedDept;
                  final label = dept?.code ?? 'All';
                  final chipColor = dept?.colorFor(brightness) ?? accent;

                  return GestureDetector(
                    onTap: () {
                      AppHaptics.light();
                      ref
                          .read(selectedDepartmentProvider.notifier)
                          .select(dept);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? chipColor
                            : AppColors.card(brightness),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isSelected
                              ? chipColor
                              : AppColors.border(brightness),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary(brightness),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Result count sub-label
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Text(
                    selectedDept == null
                        ? 'ALL DEPARTMENTS'
                        : selectedDept.fullName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.categoryTag(brightness),
                  ),
                  const Spacer(),
                  Text(
                    '${circulars.length} ${circulars.length == 1 ? 'circular' : 'circulars'}',
                    style: AppTextStyles.caption(brightness),
                  ),
                ],
              ),
            ),
          ),

          // Animated filtered circular list
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.03),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Column(
                  key: ValueKey(selectedDept?.code ?? 'ALL'),
                  children: [
                    for (int i = 0; i < circulars.length; i++) ...[
                      CircularCard(
                        circular: circulars[i],
                        onTap: () =>
                            pushCircularDetail(context, circulars[i]),
                      ),
                      if (i < circulars.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
