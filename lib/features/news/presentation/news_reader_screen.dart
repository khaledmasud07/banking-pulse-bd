import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../circulars/data/mock_circulars_data.dart';
import '../../circulars/models/circular_model.dart';
import '../../circulars/presentation/circular_detail_screen.dart';
import '../models/news_article_model.dart';

/// Opens the native distraction-free in-app article reader (no external browser).
Future<void> pushNewsReader(BuildContext context, NewsArticleModel article) {
  AppHaptics.light();
  return Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => NewsReaderScreen(article: article),
    ),
  );
}

class NewsReaderScreen extends ConsumerStatefulWidget {
  const NewsReaderScreen({super.key, required this.article});

  final NewsArticleModel article;

  @override
  ConsumerState<NewsReaderScreen> createState() => _NewsReaderScreenState();
}

class _NewsReaderScreenState extends ConsumerState<NewsReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateProgress);
  }

  void _updateProgress() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : (_scrollController.offset / max).clamp(0.0, 1.0);
    if ((next - _progress).abs() > 0.005) {
      setState(() => _progress = next);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateProgress);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _shareArticle(BuildContext context) async {
    AppHaptics.light();
    final a = widget.article;
    await Clipboard.setData(
      ClipboardData(text: '${a.headline}\n— ${a.source} (${a.readTimeLabel})'),
    );
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Article link copied to share',
      icon: CupertinoIcons.share,
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = widget.article;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final catColor = article.category.colorFor(brightness);
    final relatedCircular = MockCircularsData.findById(article.relatedCircularId);
    final isSaved = ref.watch(
      bookmarksProvider.select((s) => s.isArticleSaved(article.id)),
    );
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          article.source,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.headline(brightness).copyWith(fontSize: 15),
        ),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            AppHaptics.light();
            Navigator.of(context).pop();
          },
          child: Icon(CupertinoIcons.back, size: 22, color: accent),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () {
                AppHaptics.light();
                final added = ref
                    .read(bookmarksProvider.notifier)
                    .toggleArticle(article.id);
                showIosToast(
                  context,
                  message: added ? 'Article bookmarked' : 'Bookmark removed',
                  icon: added
                      ? CupertinoIcons.bookmark_fill
                      : CupertinoIcons.bookmark,
                );
              },
              child: Icon(
                isSaved
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                size: 20,
                color: isSaved ? accent : AppColors.textPrimary(brightness),
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.only(left: 4),
              onPressed: () => _shareArticle(context),
              child: Icon(
                CupertinoIcons.share,
                size: 20,
                color: AppColors.textPrimary(brightness),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Subtle top reading progress bar
          SizedBox(
            height: 2.5,
            width: double.infinity,
            child: Stack(
              children: [
                ColoredBox(
                  color: AppColors.border(brightness),
                  child: const SizedBox.expand(),
                ),
                FractionallySizedBox(
                  widthFactor: _progress,
                  child: ColoredBox(
                    color: catColor,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding + 36),
              children: [
                // Category pill & reading metadata
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        article.category.label.toUpperCase(),
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          color: catColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${article.readTimeLabel} · ${article.publishTimeLabel}',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Headline (respects global TextScaler automatically)
                Text(
                  article.headline,
                  style: AppTextStyles.title1(brightness).copyWith(
                    height: 1.22,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  'By ${article.author} · ${article.source}',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
                  ),
                ),

                const SizedBox(height: 18),

                // Key Takeaways box
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.card(brightness),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.border(brightness),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'KEY TAKEAWAYS',
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          color: catColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final point in article.keyTakeaways)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 5.5,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    color: catColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  point,
                                  style: AppTextStyles.callout(brightness)
                                      .copyWith(
                                    color: AppColors.textPrimary(brightness),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Native Article Paragraphs
                for (final para in article.bodyParagraphs) ...[
                  Text(
                    para,
                    style: AppTextStyles.body(brightness).copyWith(
                      fontSize: 16,
                      height: 1.62,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Embedded "Related Circular" Card
                if (relatedCircular != null) ...[
                  const SizedBox(height: 6),
                  _RelatedCircularCard(
                    circular: relatedCircular,
                    onTap: () => pushCircularDetail(context, relatedCircular),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RelatedCircularCard extends StatelessWidget {
  const _RelatedCircularCard({
    required this.circular,
    required this.onTap,
  });

  final CircularModel circular;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: deptColor.withValues(alpha: isDark ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: deptColor.withValues(alpha: isDark ? 0.35 : 0.22),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: deptColor.withValues(alpha: isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                CupertinoIcons.doc_text_fill,
                size: 20,
                color: deptColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RELATED CIRCULAR · ${circular.department.code}',
                    style: AppTextStyles.categoryTag(brightness).copyWith(
                      color: deptColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    circular.circularNumber,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    circular.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: deptColor,
            ),
          ],
        ),
      ),
    );
  }
}
