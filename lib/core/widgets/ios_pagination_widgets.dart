import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/haptics.dart';
import 'bouncing_tap.dart';
import 'glass_container.dart';

/// Standard page sizes offered across Circulars and News feeds.
const List<int> kSupportedPageSizes = [50, 100, 200];

/// Immutable paginated query payload returned by Supabase/local repositories.
@immutable
class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.totalCount,
    required this.page,
    required this.pageSize,
  });

  final List<T> items;
  final int totalCount;
  final int page;
  final int pageSize;

  int get totalPages => totalCount <= 0 ? 1 : (totalCount / pageSize).ceil();
}

/// Minimal iOS pill selector allowing `50 | 100 | 200` items per page.
class PageSizeSelectorPill extends StatelessWidget {
  const PageSizeSelectorPill({
    super.key,
    required this.pageSize,
    required this.onSelected,
  });

  final int pageSize;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);

    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: AppColors.neutralFill(brightness),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.border(brightness),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final size in kSupportedPageSizes)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (size == pageSize) return;
                HapticFeedback.selectionClick();
                onSelected(size);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutExpo,
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: size == pageSize
                      ? (isDark ? const Color(0xFF3A3A3C) : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: size == pageSize && !isDark
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 6,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  '$size',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 11,
                    fontWeight:
                        size == pageSize ? FontWeight.w800 : FontWeight.w600,
                    color: size == pageSize
                        ? accent
                        : AppColors.textSecondary(brightness),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Floating frosted-glass bottom pagination bar (`Prev | Page 1 of 12 | Next`).
class FloatingPaginationBar extends StatelessWidget {
  const FloatingPaginationBar({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.onPrev,
    required this.onNext,
  });

  final int currentPage;
  final int totalPages;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final hasPrev = currentPage > 1;
    final hasNext = currentPage < totalPages;

    return GlassContainer(
      borderRadius: BorderRadius.circular(999),
      blurSigma: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      backgroundColor: isDark
          ? const Color(0xDF1C1C1E)
          : const Color(0xECFFFFFF),
      borderColor: isDark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.black.withValues(alpha: 0.07),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PageArrowButton(
            icon: CupertinoIcons.chevron_left,
            label: 'Prev',
            enabled: hasPrev,
            accent: accent,
            onTap: onPrev,
            iconFirst: true,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Page $currentPage of $totalPages',
              style: AppTextStyles.caption(brightness).copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(brightness),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _PageArrowButton(
            icon: CupertinoIcons.chevron_right,
            label: 'Next',
            enabled: hasNext,
            accent: accent,
            onTap: onNext,
            iconFirst: false,
          ),
        ],
      ),
    );
  }
}

class _PageArrowButton extends StatelessWidget {
  const _PageArrowButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.accent,
    required this.onTap,
    required this.iconFirst,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;
  final bool iconFirst;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = enabled ? accent : AppColors.textTertiary(brightness);

    return BouncingTap(
      onTap: enabled
          ? () {
              AppHaptics.light();
              onTap();
            }
          : null,
      enableHaptic: false,
      borderRadius: BorderRadius.circular(999),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: enabled
                ? accent.withValues(alpha: 0.12)
                : AppColors.neutralFill(brightness),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (iconFirst) ...[
                Icon(icon, size: 13, color: fg),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              if (!iconFirst) ...[
                const SizedBox(width: 4),
                Icon(icon, size: 13, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Sleek iOS shimmer skeleton cards displayed while paginated data loads.
class IosShimmerSkeletonList extends StatefulWidget {
  const IosShimmerSkeletonList({
    super.key,
    this.itemCount = 5,
  });

  final int itemCount;

  @override
  State<IosShimmerSkeletonList> createState() => _IosShimmerSkeletonListState();
}

class _IosShimmerSkeletonListState extends State<IosShimmerSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      value: 0.5,
    );
    final isTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final baseColor = isDark
            ? Color.lerp(
                const Color(0xFF1C1C1E),
                const Color(0xFF2C2C2E),
                _controller.value,
              )!
            : Color.lerp(
                const Color(0xFFE9E9EE),
                const Color(0xFFF6F6FA),
                _controller.value,
              )!;

        return Column(
          children: [
            for (int i = 0; i < widget.itemCount; i++) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.card(brightness),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppColors.border(brightness),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _ShimmerBox(width: 56, height: 20, color: baseColor),
                        const SizedBox(width: 10),
                        _ShimmerBox(width: 120, height: 14, color: baseColor),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ShimmerBox(
                      width: double.infinity,
                      height: 16,
                      color: baseColor,
                    ),
                    const SizedBox(height: 8),
                    _ShimmerBox(width: 220, height: 16, color: baseColor),
                    const SizedBox(height: 14),
                    _ShimmerBox(width: 96, height: 12, color: baseColor),
                  ],
                ),
              ),
              if (i < widget.itemCount - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _ShimmerBox extends StatelessWidget {
  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

/// Animated bookmark button with `TweenSequence` bounce pop + medium haptic.
class BookmarkBounceButton extends StatefulWidget {
  const BookmarkBounceButton({
    super.key,
    required this.isSaved,
    required this.activeColor,
    required this.inactiveColor,
    required this.onToggle,
    this.semanticLabel,
    this.size = 19,
  });

  final bool isSaved;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onToggle;
  final String? semanticLabel;
  final double size;

  @override
  State<BookmarkBounceButton> createState() => _BookmarkBounceButtonState();
}

class _BookmarkBounceButtonState extends State<BookmarkBounceButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.32)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.32, end: 0.90)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.90, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.mediumImpact();
    _controller.forward(from: 0);
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel ??
          (widget.isSaved ? 'Remove bookmark' : 'Bookmark'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: ScaleTransition(
            scale: _scale,
            child: Icon(
              widget.isSaved
                  ? CupertinoIcons.bookmark_fill
                  : CupertinoIcons.bookmark,
              size: widget.size,
              color:
                  widget.isSaved ? widget.activeColor : widget.inactiveColor,
            ),
          ),
        ),
      ),
    );
  }
}
