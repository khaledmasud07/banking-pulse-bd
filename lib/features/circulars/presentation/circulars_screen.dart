import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_pagination_widgets.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../../core/widgets/staggered_entrance.dart';
import '../models/circular_model.dart';
import '../providers/circulars_provider.dart';
import 'circular_detail_screen.dart';
import 'widgets/circular_card.dart';

/// Circulars Tab with `All Circulars | Master Circulars` switcher,
/// server-side `50 | 100 | 200` pagination, 60/120fps `SliverList.builder`,
/// iOS shimmer skeletons, and pull-to-refresh.
class CircularsScreen extends ConsumerStatefulWidget {
  const CircularsScreen({super.key});

  @override
  ConsumerState<CircularsScreen> createState() => _CircularsScreenState();
}

class _CircularsScreenState extends ConsumerState<CircularsScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _spinController;
  bool _isRefreshing = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutExpo,
    );
  }

  Future<void> _handleRefresh({bool showToast = true}) async {
    if (_isRefreshing) return;
    AppHaptics.light();
    setState(() => _isRefreshing = true);
    _spinController.repeat();

    try {
      final result =
          await ref.read(paginatedCircularsProvider.notifier).refresh();
      if (!mounted) return;
      if (showToast) {
        final msg = result.newCirculars.isNotEmpty
            ? 'Circulars updated (${result.newCirculars.length} new)'
            : 'Already up to date (${result.totalCount} circulars)';
        showIosToast(
          context,
          message: msg,
          icon: CupertinoIcons.checkmark_circle_fill,
        );
      }
    } finally {
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final segment = ref.watch(circularsSegmentProvider);
    final selectedDept = ref.watch(selectedDepartmentProvider);
    final paged = ref.watch(paginatedCircularsProvider);
    final circulars = paged.items;
    final accent = AppColors.accent(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final double navClearance =
        (bottomPadding > 0 ? bottomPadding + 6.0 : 14.0) + 64.0;
    final double listBottomSpace = navClearance + 76.0;

    final chipOptions = <BbDepartment?>[null, ...BbDepartment.values];

    return ColoredBox(
      color: AppColors.background(brightness),
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.paddingOf(context).top + 12,
                  16,
                  10,
                ),
                sliver: SliverToBoxAdapter(
                  child: IosScreenHeader(
                    eyebrow: 'BANGLADESH BANK',
                    title: 'Circulars',
                    trailing: Semantics(
                      button: true,
                      label: 'Refresh Circulars',
                      child: BouncingTap(
                        onTap: () => _handleRefresh(showToast: true),
                        borderRadius: BorderRadius.circular(999),
                        enableHaptic: false,
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: GlassContainer(
                            borderRadius: BorderRadius.circular(999),
                            blurSigma: 20,
                            backgroundColor: isDark
                                ? const Color(0xCC1C1C1E)
                                : const Color(0xE6FFFFFF),
                            borderColor: AppColors.border(brightness),
                            shadows: const [],
                            child: Center(
                              child: RotationTransition(
                                turns: _spinController,
                                child: Icon(
                                  CupertinoIcons.refresh,
                                  size: 18,
                                  color: accent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              CupertinoSliverRefreshControl(
                onRefresh: () => _handleRefresh(showToast: true),
              ),

              // Prominent All Circulars | Master Circulars luminous sliding switcher
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: GlassContainer(
                    borderRadius: BorderRadius.circular(15),
                    blurSigma: 18,
                    padding: const EdgeInsets.all(4),
                    backgroundColor: isDark
                        ? const Color(0xCC17191D)
                        : const Color(0xE8ECEFF5),
                    borderColor: AppColors.border(brightness),
                    shadows: const [],
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const segs = CircularsSegment.values;
                        final pillW = constraints.maxWidth / segs.length;
                        final activeIdx = segs.indexOf(segment);
                        final glowColor = segment == CircularsSegment.master
                            ? (isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF059669))
                            : (isDark
                                ? const Color(0xFF818CF8)
                                : const Color(0xFF4F46E5));

                        return SizedBox(
                          height: 40,
                          child: Stack(
                            children: [
                              AnimatedPositioned(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutExpo,
                                left: activeIdx * pillW,
                                top: 0,
                                bottom: 0,
                                width: pillW,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: isDark
                                          ? [
                                              glowColor.withValues(alpha: 0.28),
                                              glowColor.withValues(alpha: 0.14),
                                            ]
                                          : [
                                              Colors.white,
                                              glowColor.withValues(alpha: 0.10),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: glowColor.withValues(
                                        alpha: isDark ? 0.52 : 0.36,
                                      ),
                                      width: 0.8,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: glowColor.withValues(
                                          alpha: isDark ? 0.24 : 0.20,
                                        ),
                                        blurRadius: 11,
                                        spreadRadius: 0.4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (final seg in segs)
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          if (seg == segment) return;
                                          AppHaptics.light();
                                          ref
                                              .read(
                                                circularsSegmentProvider
                                                    .notifier,
                                              )
                                              .select(seg);
                                          _scrollToTop();
                                        },
                                        child: Center(
                                          child: Text(
                                            seg.label,
                                            style: AppTextStyles.subheadline(
                                              brightness,
                                            ).copyWith(
                                              fontWeight: seg == segment
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: seg == segment
                                                  ? glowColor
                                                  : AppColors.textSecondary(
                                                      brightness,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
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

                      return BouncingTap(
                        onTap: () {
                          ref
                              .read(selectedDepartmentProvider.notifier)
                              .select(dept);
                          _scrollToTop();
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? LinearGradient(
                                    colors: [
                                      chipColor,
                                      chipColor.withValues(alpha: 0.84),
                                    ],
                                  )
                                : null,
                            color: isSelected
                                ? null
                                : AppColors.card(brightness),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isSelected
                                  ? chipColor.withValues(alpha: 0.9)
                                  : AppColors.border(brightness),
                              width: isSelected ? 0.8 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: chipColor.withValues(
                                        alpha: isDark ? 0.34 : 0.24,
                                      ),
                                      blurRadius: 10,
                                      spreadRadius: 0.3,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : const [],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            label,
                            style:
                                AppTextStyles.subheadline(brightness).copyWith(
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

              // Sub-header with category title, total count, and 50 | 100 | 200 selector
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              segment == CircularsSegment.master
                                  ? 'CORE MASTER GUIDELINES'
                                  : (selectedDept == null
                                      ? 'ALL DEPARTMENTS'
                                      : selectedDept.fullName.toUpperCase()),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.categoryTag(brightness),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${paged.totalCount} ${paged.totalCount == 1 ? 'circular' : 'circulars'}',
                              style: AppTextStyles.caption(brightness).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PageSizeSelectorPill(
                        pageSize: paged.pageSize,
                        onSelected: (size) {
                          ref
                              .read(paginatedCircularsProvider.notifier)
                              .setPageSize(size);
                          _scrollToTop();
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Shimmer Skeletons OR Empty Card OR 60/120fps Lazy SliverList.builder
              if (paged.isLoading)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, listBottomSpace),
                  sliver: const SliverToBoxAdapter(
                    child: IosShimmerSkeletonList(itemCount: 5),
                  ),
                )
              else if (circulars.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, listBottomSpace),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.card(brightness),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border(brightness)),
                      ),
                      child: Text(
                        'No circulars found for this department filter.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.callout(brightness),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, listBottomSpace),
                  sliver: SliverList.builder(
                    itemCount: circulars.length,
                    itemBuilder: (context, index) {
                      final circular = circulars[index];
                      final cardWidget = segment == CircularsSegment.master
                          ? _MasterCircularCard(
                              circular: circular,
                              onTap: () => pushCircularDetail(
                                context,
                                circular,
                                heroTag: 'circ_master_${circular.id}',
                              ),
                            )
                          : CircularCard(
                              circular: circular,
                              heroTag: 'circ_feed_${circular.id}',
                              onTap: () => pushCircularDetail(
                                context,
                                circular,
                                heroTag: 'circ_feed_${circular.id}',
                              ),
                            );

                      return RepaintBoundary(
                        key: ValueKey(
                          'p${paged.page}_${segment.name}_${circular.id}',
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: index < circulars.length - 1 ? 12 : 0,
                          ),
                          child: StaggeredEntrance(
                            index: index,
                            animate: index < 7,
                            child: cardWidget,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),

          // Floating Frosted-Glass Pagination Bar above Bottom Tab Bar
          if (!paged.isLoading && paged.totalCount > 0)
            Positioned(
              left: 16,
              right: 16,
              bottom: navClearance + 10,
              child: Center(
                child: FloatingPaginationBar(
                  currentPage: paged.page,
                  totalPages: paged.totalPages,
                  onPrev: () {
                    ref
                        .read(paginatedCircularsProvider.notifier)
                        .goToPage(paged.page - 1);
                    _scrollToTop();
                  },
                  onNext: () {
                    ref
                        .read(paginatedCircularsProvider.notifier)
                        .goToPage(paged.page + 1);
                    _scrollToTop();
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MasterCircularCard extends StatelessWidget {
  const _MasterCircularCard({
    required this.circular,
    required this.onTap,
  });

  final CircularModel circular;
  final VoidCallback onTap;

  IconData _categoryIcon() {
    final lower =
        '${circular.masterCategory ?? ''} ${circular.title}'.toLowerCase();
    if (lower.contains('foreign') || lower.contains('gfet')) {
      return CupertinoIcons.globe;
    }
    if (lower.contains('borrower') || lower.contains('exposure')) {
      return CupertinoIcons.chart_pie_fill;
    }
    if (lower.contains('risk') || lower.contains('governance')) {
      return CupertinoIcons.shield_lefthalf_fill;
    }
    if (lower.contains('bfiu') || lower.contains('mlpa')) {
      return CupertinoIcons.lock_shield_fill;
    }
    if (lower.contains('crr') || lower.contains('slr')) {
      return CupertinoIcons.layers_alt_fill;
    }
    return CupertinoIcons.doc_text_fill;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: deptColor.withValues(alpha: isDark ? 0.34 : 0.22),
            width: 1,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: deptColor.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                    spreadRadius: -4,
                  ),
                ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: deptColor.withValues(alpha: isDark ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(_categoryIcon(), size: 21, color: deptColor),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'MASTER · ${circular.department.code}',
                          style: AppTextStyles.categoryTag(brightness).copyWith(
                            color: emerald,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        CupertinoIcons.pin_fill,
                        size: 13,
                        color: deptColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    circular.masterCategory ?? circular.circularNumber,
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: deptColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Hero(
                    tag: 'circ_master_${circular.id}',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        circular.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headline(brightness).copyWith(
                          fontSize: 15,
                          height: 1.28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.calendar,
                        size: 12,
                        color: AppColors.textTertiary(brightness),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${circular.circularNumber} · ${circular.formattedIssueDate}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Icon(
                CupertinoIcons.chevron_right,
                size: 15,
                color: AppColors.textTertiary(brightness),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
