import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/bookmarks_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/news_article_model.dart';

/// Editorial Apple News-style card supporting featured and standard layouts.
class NewsCard extends ConsumerWidget {
  const NewsCard({
    super.key,
    required this.article,
    required this.onTap,
    this.featured = false,
  });

  final NewsArticleModel article;
  final VoidCallback onTap;
  final bool featured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final catColor = article.category.colorFor(brightness);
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
                  const Spacer(),
                  _BookmarkButton(
                    isSaved: isSaved,
                    color: Colors.white,
                    onTap: () {
                      AppHaptics.light();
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
              const SizedBox(height: 16),
              Text(
                article.headline,
                style: AppTextStyles.title2(brightness).copyWith(
                  color: Colors.white,
                  height: 1.24,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                article.excerpt,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.callout(brightness).copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    '${article.source} · ${article.publishTimeLabel} · ${article.readTimeLabel}',
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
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
                const Spacer(),
                _BookmarkButton(
                  isSaved: isSaved,
                  color: isSaved
                      ? AppColors.accent(brightness)
                      : AppColors.textTertiary(brightness),
                  onTap: () {
                    AppHaptics.light();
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
            Text(
              article.headline,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.headline(brightness).copyWith(
                fontSize: 15.5,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              article.excerpt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.callout(brightness).copyWith(
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${article.source} · ${article.publishTimeLabel}',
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

class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({
    required this.isSaved,
    required this.color,
    required this.onTap,
  });

  final bool isSaved;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Icon(
          isSaved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
          size: 18,
          color: color,
        ),
      ),
    );
  }
}
