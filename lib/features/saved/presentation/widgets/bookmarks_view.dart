import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/bookmarks_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../../circulars/models/circular_model.dart';
import '../../../circulars/presentation/circular_detail_screen.dart';
import '../../../circulars/providers/circulars_provider.dart';
import '../../../news/presentation/news_reader_screen.dart';
import '../../../news/presentation/widgets/news_card.dart';
import '../../../news/providers/news_provider.dart';
import '../../providers/offline_cache_provider.dart';

enum _BookmarkFilter {
  all('All'),
  circulars('Circulars'),
  news('News');

  const _BookmarkFilter(this.label);

  final String label;
}

/// Bookmarks tab view with filter chips, offline download status, and iOS
/// swipe-to-remove.
class BookmarksView extends ConsumerStatefulWidget {
  const BookmarksView({super.key});

  @override
  ConsumerState<BookmarksView> createState() => _BookmarksViewState();
}

class _BookmarksViewState extends ConsumerState<BookmarksView> {
  _BookmarkFilter _filter = _BookmarkFilter.all;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);
    final bookmarks = ref.watch(bookmarksProvider);

    final savedCirculars = _filter == _BookmarkFilter.news
        ? const <CircularModel>[]
        : ref
            .watch(circularsDataProvider)
            .where((c) => bookmarks.isCircularSaved(c.id))
            .toList(growable: false);

    final savedArticles = _filter == _BookmarkFilter.circulars
        ? const []
        : ref
            .watch(newsArticlesProvider)
            .where((a) => bookmarks.isArticleSaved(a.id))
            .toList(growable: false);

    final isEmpty = savedCirculars.isEmpty && savedArticles.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Chips: All | Circulars | News
        Row(
          children: _BookmarkFilter.values.map((f) {
            final selected = _filter == f;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: BouncingTap(
                onTap: () => setState(() => _filter = f),
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7.5,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? accent : AppColors.card(brightness),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? accent : AppColors.border(brightness),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    f.label,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? Colors.white
                          : AppColors.textPrimary(brightness),
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        if (isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border(brightness), width: 1),
            ),
            child: Column(
              children: [
                Icon(
                  CupertinoIcons.bookmark,
                  size: 28,
                  color: AppColors.textTertiary(brightness),
                ),
                const SizedBox(height: 10),
                Text(
                  'No bookmarks here',
                  style: AppTextStyles.headline(brightness),
                ),
                const SizedBox(height: 4),
                Text(
                  'Bookmark circulars or news articles to read anytime.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.callout(brightness),
                ),
              ],
            ),
          )
        else ...[
          if (savedCirculars.isNotEmpty) ...[
            Text(
              'CIRCULARS (${savedCirculars.length})',
              style: AppTextStyles.categoryTag(brightness),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < savedCirculars.length; i++) ...[
              Dismissible(
                key: ValueKey('bm_circ_${savedCirculars[i].id}'),
                direction: DismissDirection.endToStart,
                background: _SwipeRemoveBg(brightness: brightness),
                onDismissed: (_) {
                  AppHaptics.medium();
                  ref
                      .read(bookmarksProvider.notifier)
                      .toggleCircular(savedCirculars[i].id);
                  showIosToast(
                    context,
                    message: 'Removed from Bookmarks',
                    icon: CupertinoIcons.bookmark,
                  );
                },
                child: _BookmarkedCircularTile(
                  circular: savedCirculars[i],
                ),
              ),
              if (i < savedCirculars.length - 1) const SizedBox(height: 12),
            ],
          ],
          if (savedArticles.isNotEmpty) ...[
            SizedBox(height: savedCirculars.isNotEmpty ? 20 : 0),
            Text(
              'NEWS (${savedArticles.length})',
              style: AppTextStyles.categoryTag(brightness),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < savedArticles.length; i++) ...[
              Dismissible(
                key: ValueKey('bm_news_${savedArticles[i].id}'),
                direction: DismissDirection.endToStart,
                background: _SwipeRemoveBg(brightness: brightness),
                onDismissed: (_) {
                  AppHaptics.medium();
                  ref
                      .read(bookmarksProvider.notifier)
                      .toggleArticle(savedArticles[i].id);
                  showIosToast(
                    context,
                    message: 'Removed from Bookmarks',
                    icon: CupertinoIcons.bookmark,
                  );
                },
                child: NewsCard(
                  article: savedArticles[i],
                  heroTag: 'news_saved_${savedArticles[i].id}',
                  onTap: () => pushNewsReader(
                    context,
                    savedArticles[i],
                    heroTag: 'news_saved_${savedArticles[i].id}',
                  ),
                ),
              ),
              if (i < savedArticles.length - 1) const SizedBox(height: 12),
            ],
          ],
        ],
      ],
    );
  }
}

class _BookmarkedCircularTile extends ConsumerWidget {
  const _BookmarkedCircularTile({required this.circular});

  final CircularModel circular;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final cacheState = ref.watch(offlineCacheProvider);
    final cached = cacheState.entryFor(circular.id);
    final downloading = cacheState.isDownloading(circular.id);

    return BouncingTap(
      onTap: () => pushCircularDetail(
        context,
        circular,
        heroTag: 'circ_saved_${circular.id}',
      ),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border(brightness), width: 1),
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
                // Offline indicator / download trigger
                if (downloading)
                  const CupertinoActivityIndicator(radius: 8)
                else if (cached != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: isDark ? 0.20 : 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.checkmark_circle_fill,
                          size: 12,
                          color: emerald,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          cached.formattedSize,
                          style: AppTextStyles.caption(brightness).copyWith(
                            color: emerald,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      AppHaptics.light();
                      final entry = await ref
                          .read(offlineCacheProvider.notifier)
                          .cacheCircular(circular);
                      if (!context.mounted) return;
                      if (entry != null) {
                        showIosToast(
                          context,
                          message: 'Saved offline (${entry.formattedSize})',
                          icon: CupertinoIcons.checkmark_circle_fill,
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.cloud_download,
                            size: 13,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Save PDF',
                            style: AppTextStyles.caption(brightness).copyWith(
                              color: accent,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              circular.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.headline(brightness).copyWith(
                fontSize: 15,
                height: 1.28,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Issued ${circular.formattedIssueDate} · Swipe left to remove',
              style: AppTextStyles.caption(brightness),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeRemoveBg extends StatelessWidget {
  const _SwipeRemoveBg({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 22),
      decoration: BoxDecoration(
        color: AppColors.negative(brightness),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Icon(CupertinoIcons.trash, color: Colors.white, size: 22),
    );
  }
}
