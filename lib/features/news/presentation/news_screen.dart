import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../../core/widgets/staggered_entrance.dart';
import '../models/news_article_model.dart';
import '../providers/news_provider.dart';
import 'news_reader_screen.dart';
import 'widgets/news_card.dart';

/// News Tab with Apple News-style editorial feed, search bar, `All | বাংলা | EN`
/// switcher, category chips, iOS pull-to-refresh, and 100% native in-app reader.
class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isRefreshing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh({bool showToast = true}) async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    AppHaptics.light();
    try {
      final count = await ref
          .read(newsArticlesProvider.notifier)
          .refresh(includeRss: true);
      if (mounted && showToast) {
        showIosToast(
          context,
          message: 'News feed updated ($count briefings)',
          icon: CupertinoIcons.checkmark_circle_fill,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    final articles = ref.watch(filteredNewsArticlesProvider);
    final langFilter = ref.watch(newsLanguageFilterProvider);
    final categoryFilter = ref.watch(newsCategoryFilterProvider);
    final query = ref.watch(newsSearchQueryProvider);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;

    final featured = articles.isNotEmpty ? articles.first : null;
    final rest = articles.length > 1
        ? articles.skip(1).toList(growable: false)
        : const <NewsArticleModel>[];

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
              8,
            ),
            sliver: SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'SECTOR BRIEFING',
                title: 'News',
                trailing: Semantics(
                  button: true,
                  label: 'Refresh News',
                  child: BouncingTap(
                    onTap: () => _handleRefresh(showToast: true),
                    borderRadius: BorderRadius.circular(999),
                    enableHaptic: false,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.card(brightness),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.border(brightness),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: _isRefreshing
                            ? const CupertinoActivityIndicator(radius: 8)
                            : Icon(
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

          CupertinoSliverRefreshControl(
            onRefresh: () => _handleRefresh(showToast: false),
          ),

          // Compact In-Tab Search + All | বাংলা | EN Switcher
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: CupertinoSearchTextField(
                          controller: _searchController,
                          placeholder: 'Search news, banks, FX, NPL...',
                          onChanged: (v) => ref
                              .read(newsSearchQueryProvider.notifier)
                              .update(v),
                          onSuffixTap: () {
                            _searchController.clear();
                            ref.read(newsSearchQueryProvider.notifier).clear();
                          },
                          backgroundColor: AppColors.card(brightness),
                          borderRadius: BorderRadius.circular(14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 9,
                          ),
                          style: AppTextStyles.subheadline(brightness).copyWith(
                            color: AppColors.textPrimary(brightness),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GlassContainer(
                        borderRadius: BorderRadius.circular(12),
                        blurSigma: 16,
                        padding: const EdgeInsets.all(3),
                        backgroundColor: isDark
                            ? const Color(0xCC1C1C1E)
                            : const Color(0xFFE5E5EA),
                        borderColor: AppColors.border(brightness),
                        shadows: const [],
                        child: CupertinoSlidingSegmentedControl<NewsLanguageFilter>(
                          groupValue: langFilter,
                          thumbColor:
                              isDark ? const Color(0xFF3A3A3C) : Colors.white,
                          backgroundColor: Colors.transparent,
                          onValueChanged: (value) {
                            if (value == null) return;
                            AppHaptics.light();
                            ref
                                .read(newsLanguageFilterProvider.notifier)
                                .select(value);
                          },
                          children: {
                            for (final lang in NewsLanguageFilter.values)
                              lang: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 6,
                                ),
                                child: Text(
                                  lang.label,
                                  style: AppTextStyles.caption(brightness)
                                      .copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary(brightness),
                                  ),
                                ),
                              ),
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Scrollable Category Filter Chips
          SliverToBoxAdapter(
            child: SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: NewsFilterChip.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final chip = NewsFilterChip.values[index];
                  final isSelected = chip == categoryFilter;

                  return BouncingTap(
                    onTap: () => ref
                        .read(newsCategoryFilterProvider.notifier)
                        .select(chip),
                    borderRadius: BorderRadius.circular(999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? emerald
                            : AppColors.card(brightness),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isSelected
                              ? emerald
                              : AppColors.border(brightness),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        chip.label,
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary(brightness),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          if (featured == null)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 28, 16, bottomSpace),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card(brightness),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border(brightness)),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        CupertinoIcons.news,
                        size: 36,
                        color: AppColors.textTertiary(brightness),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No matching briefings',
                        style: AppTextStyles.headline(brightness),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        query.isNotEmpty
                            ? 'Try another keyword or clear language/category filters.'
                            : 'No articles matched the active filter.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption(brightness),
                      ),
                      const SizedBox(height: 14),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        color: accent,
                        borderRadius: BorderRadius.circular(999),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(newsSearchQueryProvider.notifier).clear();
                          ref
                              .read(newsLanguageFilterProvider.notifier)
                              .select(NewsLanguageFilter.all);
                          ref
                              .read(newsCategoryFilterProvider.notifier)
                              .select(NewsFilterChip.all);
                        },
                        child: const Text(
                          'Reset Filters',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            // Featured editorial story
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverToBoxAdapter(
                child: NewsCard(
                  article: featured,
                  featured: true,
                  heroTag: 'news_feed_${featured.id}',
                  onTap: () => pushNewsReader(
                    context,
                    featured,
                    heroTag: 'news_feed_${featured.id}',
                  ),
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      'LATEST BRIEFINGS',
                      style: AppTextStyles.categoryTag(brightness),
                    ),
                    const Spacer(),
                    Text(
                      '${articles.length} cached',
                      style: AppTextStyles.caption(brightness),
                    ),
                  ],
                ),
              ),
            ),

            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
              sliver: SliverList.separated(
                itemCount: rest.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final article = rest[index];
                  return StaggeredEntrance(
                    index: index,
                    child: NewsCard(
                      article: article,
                      heroTag: 'news_feed_${article.id}',
                      onTap: () => pushNewsReader(
                        context,
                        article,
                        heroTag: 'news_feed_${article.id}',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
