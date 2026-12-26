import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/bookmarks_provider.dart';
import '../../../../core/repositories/news_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/highlighted_text.dart';
import '../../../../core/widgets/ios_pagination_widgets.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/news_article_model.dart';

/// Editorial Apple News-style card with optional rounded thumbnail,
/// `High Impact` badge on featured stories, and Bangla/English typography.
class NewsCard extends ConsumerWidget {
  const NewsCard({
    super.key,
    required this.article,
    required this.onTap,
    this.featured = false,
    this.heroTag,
    this.highlightTerms = const [],
  });

  final NewsArticleModel article;
  final VoidCallback onTap;
  final bool featured;
  final String? heroTag;
  final List<String> highlightTerms;

  TextStyle _adaptiveTitleStyle(
    BuildContext context, {
    required double fontSize,
    required Color color,
    double height = 1.28,
  }) {
    final brightness = Theme.of(context).brightness;
    if (AppTextStyles.containsBangla(article.headline)) {
      return GoogleFonts.notoSansBengali(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: height + 0.06,
        color: color,
      );
    }
    return (featured
            ? AppTextStyles.title2(brightness)
            : AppTextStyles.headline(brightness))
        .copyWith(
      fontSize: fontSize,
      color: color,
      height: height,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final catColor = article.category.colorFor(brightness);
    final hasImage =
        !NewsRepository.isPlaceholderImageUrl(article.imageUrl);
    final isSaved = ref.watch(
      bookmarksProvider.select((s) => s.isArticleSaved(article.id)),
    );

    if (featured) {
      return BouncingTap(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF132920),
                      const Color(0xFF1C1C1E),
                    ]
                  : [
                      const Color(0xFF006A4E),
                      const Color(0xFF094B3A),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.5,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      article.category.label.toUpperCase(),
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (article.isFeatured) ...[
                    const SizedBox(width: 7),
                    const _HighImpactBadge(onDarkBanner: true),
                  ],
                  const Spacer(),
                  BookmarkBounceButton(
                    isSaved: isSaved,
                    activeColor: Colors.white,
                    inactiveColor: Colors.white,
                    onToggle: () {
                      final added = ref
                          .read(bookmarksProvider.notifier)
                          .toggleArticle(article.id);
                      showIosToast(
                        context,
                        message: added
                            ? 'Article bookmarked'
                            : 'Bookmark removed',
                        icon: added
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                      );
                    },
                  ),
                ],
              ),
              if (hasImage) ...[
                const SizedBox(height: 14),
                _ArticleThumbnail(
                  imageUrl: article.imageUrl!,
                  height: 144,
                  width: double.infinity,
                  borderRadius: 16,
                ),
              ],
              const SizedBox(height: 14),
              if (heroTag != null)
                Hero(
                  tag: heroTag!,
                  child: Material(
                    type: MaterialType.transparency,
                    child: HighlightedText(
                      text: article.headline,
                      highlightTerms: highlightTerms,
                      style: _adaptiveTitleStyle(
                        context,
                        fontSize: 19,
                        color: Colors.white,
                        height: 1.24,
                      ),
                    ),
                  ),
                )
              else
                HighlightedText(
                  text: article.headline,
                  highlightTerms: highlightTerms,
                  style: _adaptiveTitleStyle(
                    context,
                    fontSize: 19,
                    color: Colors.white,
                    height: 1.24,
                  ),
                ),
              const SizedBox(height: 8),
              HighlightedText(
                text: article.excerpt,
                highlightTerms: highlightTerms,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.callout(brightness).copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${article.source} · ${article.publishTimeLabel} · ${article.readTimeLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(brightness).copyWith(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    CupertinoIcons.arrow_right_circle_fill,
                    size: 18,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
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
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: isDark ? 0.22 : 0.11),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    article.category.label.toUpperCase(),
                    style: AppTextStyles.categoryTag(brightness).copyWith(
                      color: catColor,
                    ),
                  ),
                ),
                if (article.isFeatured) ...[
                  const SizedBox(width: 6),
                  const _HighImpactBadge(onDarkBanner: false),
                ],
                const Spacer(),
                BookmarkBounceButton(
                  isSaved: isSaved,
                  activeColor: AppColors.accent(brightness),
                  inactiveColor: AppColors.textTertiary(brightness),
                  onToggle: () {
                    final added = ref
                        .read(bookmarksProvider.notifier)
                        .toggleArticle(article.id);
                    showIosToast(
                      context,
                      message:
                          added ? 'Article bookmarked' : 'Bookmark removed',
                      icon: added
                          ? CupertinoIcons.bookmark_fill
                          : CupertinoIcons.bookmark,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (heroTag != null)
                        Hero(
                          tag: heroTag!,
                          child: Material(
                            type: MaterialType.transparency,
                            child: HighlightedText(
                              text: article.headline,
                              highlightTerms: highlightTerms,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: _adaptiveTitleStyle(
                                context,
                                fontSize: 15.5,
                                color: AppColors.textPrimary(brightness),
                                height: 1.3,
                              ),
                            ),
                          ),
                        )
                      else
                        HighlightedText(
                          text: article.headline,
                          highlightTerms: highlightTerms,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: _adaptiveTitleStyle(
                            context,
                            fontSize: 15.5,
                            color: AppColors.textPrimary(brightness),
                            height: 1.3,
                          ),
                        ),
                      const SizedBox(height: 6),
                      HighlightedText(
                        text: article.excerpt,
                        highlightTerms: highlightTerms,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.callout(brightness).copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasImage) ...[
                  const SizedBox(width: 12),
                  _ArticleThumbnail(
                    imageUrl: article.imageUrl!,
                    width: 78,
                    height: 78,
                    borderRadius: 14,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: HighlightedText(
                    text: '${article.source} · ${article.publishTimeLabel}',
                    highlightTerms: highlightTerms,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  CupertinoIcons.clock,
                  size: 12,
                  color: AppColors.textTertiary(brightness),
                ),
                const SizedBox(width: 4),
                Text(
                  article.readTimeLabel,
                  style: AppTextStyles.caption(brightness),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HighImpactBadge extends StatelessWidget {
  const _HighImpactBadge({required this.onDarkBanner});

  final bool onDarkBanner;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final amber = AppColors.warning(brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: onDarkBanner
            ? const Color(0x33FF9F0A)
            : amber.withValues(alpha: brightness == Brightness.dark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: amber.withValues(alpha: onDarkBanner ? 0.55 : 0.30),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.flame_fill,
            size: 10,
            color: onDarkBanner ? const Color(0xFFFFD60A) : amber,
          ),
          const SizedBox(width: 3),
          Text(
            'High Impact',
            style: AppTextStyles.categoryTag(brightness).copyWith(
              fontSize: 9.5,
              color: onDarkBanner ? const Color(0xFFFFD60A) : amber,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleThumbnail extends StatelessWidget {
  const _ArticleThumbnail({
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.borderRadius,
  });

  final String imageUrl;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        placeholder: (context, _) => Container(
          width: width,
          height: height,
          color: AppColors.neutralFill(brightness),
        ),
        errorWidget: (context, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}
