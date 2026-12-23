import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../circulars/presentation/circular_detail_screen.dart';
import '../../circulars/presentation/widgets/circular_card.dart';
import '../../news/presentation/news_reader_screen.dart';
import '../../news/presentation/widgets/news_card.dart';
import '../providers/search_provider.dart';
import 'widgets/search_filter_sheet.dart';

/// Phase 2 Advanced Search Tab with frosted-glass debounced search, segmented
/// scope control, multi-criteria filter sheet, and recent search chips.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      ref.read(searchProvider.notifier).setQuery(value);
    });
  }

  void _submitQuery(String value) {
    _debounce?.cancel();
    ref.read(searchProvider.notifier).setQuery(value);
    ref.read(searchProvider.notifier).recordRecent(value);
  }

  void _applyChip(String term) {
    AppHaptics.light();
    _debounce?.cancel();
    _controller.text = term;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    ref.read(searchProvider.notifier).setQuery(term);
    ref.read(searchProvider.notifier).recordRecent(term);
  }

  void _clearQuery() {
    AppHaptics.selection();
    _debounce?.cancel();
    _controller.clear();
    ref.read(searchProvider.notifier).setQuery('');
  }

  Future<void> _openFilterSheet() async {
    final current = ref.read(searchProvider).filters;
    final updated = await showSearchFilterSheet(
      context,
      initialFilters: current,
    );
    if (updated != null && mounted) {
      ref.read(searchProvider.notifier).setFilters(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);
    final results = ref.watch(searchResultsProvider);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;

    final hasActiveSearch =
        searchState.query.trim().isNotEmpty || searchState.filters.hasAny;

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
                eyebrow: 'DISCOVER',
                title: 'Search',
              ),
            ),
          ),

          // Frosted-glass search input + Advanced Filter button
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: GlassContainer(
                      borderRadius: BorderRadius.circular(16),
                      blurSigma: 20,
                      backgroundColor: isDark
                          ? const Color(0xCC1C1C1E)
                          : const Color(0xE6FFFFFF),
                      borderColor: AppColors.border(brightness),
                      shadows: const [],
                      child: CupertinoSearchTextField(
                        controller: _controller,
                        placeholder: 'BRPD 14, LC, NPL, or headline',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        backgroundColor: Colors.transparent,
                        style: AppTextStyles.body(brightness),
                        placeholderStyle:
                            AppTextStyles.body(brightness).copyWith(
                          color: AppColors.textTertiary(brightness),
                          fontSize: 14.5,
                        ),
                        onChanged: _onQueryChanged,
                        onSubmitted: _submitQuery,
                        onSuffixTap: _clearQuery,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: 'Open advanced search filters',
                    child: GestureDetector(
                      onTap: _openFilterSheet,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: searchState.filters.hasAny
                                  ? accent
                                  : AppColors.card(brightness),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: searchState.filters.hasAny
                                    ? accent
                                    : AppColors.border(brightness),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              CupertinoIcons.slider_horizontal_3,
                              size: 20,
                              color: searchState.filters.hasAny
                                  ? Colors.white
                                  : AppColors.textPrimary(brightness),
                            ),
                          ),
                          if (searchState.filters.hasAny)
                            Positioned(
                              top: -4,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandEmerald(brightness),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${searchState.filters.activeFilterCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Segmented Scope Switcher (All / Circulars / News)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<SearchScope>(
                  groupValue: searchState.scope,
                  thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                  backgroundColor: AppColors.neutralFill(brightness),
                  onValueChanged: (scope) {
                    if (scope == null) return;
                    AppHaptics.light();
                    ref.read(searchProvider.notifier).setScope(scope);
                  },
                  children: {
                    for (final scope in SearchScope.values)
                      scope: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          scope.label,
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

          // Recent Searches section when search bar is empty
          if (!hasActiveSearch) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      'RECENT SEARCHES',
                      style: AppTextStyles.categoryTag(brightness),
                    ),
                    const Spacer(),
                    if (searchState.recentSearches.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          AppHaptics.selection();
                          ref
                              .read(searchProvider.notifier)
                              .clearRecentSearches();
                        },
                        child: Text(
                          'Clear',
                          style: AppTextStyles.caption(brightness).copyWith(
                            color: accent,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (searchState.recentSearches.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: searchState.recentSearches.map((term) {
                      return GestureDetector(
                        onTap: () => _applyChip(term),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.card(brightness),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.border(brightness),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.clock,
                                size: 12.5,
                                color: AppColors.textTertiary(brightness),
                              ),
                              const SizedBox(width: 5.5),
                              Text(
                                term,
                                style: AppTextStyles.subheadline(brightness)
                                    .copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary(brightness),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'No recent searches.',
                    style: AppTextStyles.caption(brightness),
                  ),
                ),
              ),
          ],

          // Active Filters bar (when filters are active)
          if (searchState.filters.hasAny)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Icon(
                      CupertinoIcons.line_horizontal_3_decrease,
                      size: 13,
                      color: accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${searchState.filters.activeFilterCount} filter${searchState.filters.activeFilterCount == 1 ? '' : 's'} active',
                        style: AppTextStyles.caption(brightness).copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        AppHaptics.selection();
                        ref.read(searchProvider.notifier).resetFilters();
                      },
                      child: Text(
                        'Reset filters',
                        style: AppTextStyles.caption(brightness).copyWith(
                          color: AppColors.negative(brightness),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Live Results summary header
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Text(
                    hasActiveSearch ? 'RESULTS' : 'BROWSE ALL',
                    style: AppTextStyles.categoryTag(brightness),
                  ),
                  const Spacer(),
                  Text(
                    '${results.totalCount} found',
                    style: AppTextStyles.caption(brightness),
                  ),
                ],
              ),
            ),
          ),

          if (results.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomSpace),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card(brightness),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppColors.border(brightness),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        CupertinoIcons.search,
                        size: 28,
                        color: AppColors.textTertiary(brightness),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No matching circulars or news',
                        style: AppTextStyles.headline(brightness),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Try a broader keyword or clear active filters.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.callout(brightness),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            if (results.circulars.isNotEmpty) ...[
              if (searchState.scope == SearchScope.all)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Circulars (${results.circulars.length})',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  results.articles.isEmpty ? bottomSpace : 16,
                ),
                sliver: SliverList.separated(
                  itemCount: results.circulars.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = results.circulars[index];
                    return CircularCard(
                      circular: item,
                      onTap: () => pushCircularDetail(context, item),
                    );
                  },
                ),
              ),
            ],
            if (results.articles.isNotEmpty) ...[
              if (searchState.scope == SearchScope.all)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'News (${results.articles.length})',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
                sliver: SliverList.separated(
                  itemCount: results.articles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final article = results.articles[index];
                    return NewsCard(
                      article: article,
                      onTap: () => pushNewsReader(context, article),
                    );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
