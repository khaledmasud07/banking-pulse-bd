import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../core/widgets/ios_modal_sheet.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../circulars/models/circular_model.dart';
import '../../circulars/presentation/circular_detail_screen.dart';
import '../../circulars/presentation/widgets/circular_card.dart';
import '../../news/presentation/news_reader_screen.dart';
import '../../news/presentation/widgets/news_card.dart';
import '../providers/search_provider.dart';
import 'widgets/search_filter_sheet.dart';

/// Upgraded Search Tab modeled after `bb.org.bd`'s official circular search:
/// - Department pill selector (`All`, `BRPD`, `FEID`, `DOS`, `DFIM`, `PSD`, `SMESPD`, `ACD`)
/// - Circular No. input
/// - From Date & To Date iOS `CupertinoDatePicker` selectors
/// - Keyword / Title real-time debounced Supabase search bar
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _keywordController = TextEditingController();
  Timer? _debounce;
  bool _filtersExpanded = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _debounce?.cancel();
    _keywordController.dispose();
    super.dispose();
  }

  void _onKeywordChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      ref.read(searchProvider.notifier).setQuery(value);
    });
  }

  void _submitKeyword(String value) {
    _debounce?.cancel();
    ref.read(searchProvider.notifier).setQuery(value);
    ref.read(searchProvider.notifier).recordRecent(value);
  }

  void _applyChip(String term) {
    AppHaptics.light();
    _debounce?.cancel();
    _keywordController.text = term;
    _keywordController.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    ref.read(searchProvider.notifier).setQuery(term);
    ref.read(searchProvider.notifier).recordRecent(term);
  }

  void _resetAll() {
    AppHaptics.selection();
    _debounce?.cancel();
    _keywordController.clear();
    ref.read(searchProvider.notifier).resetAllCriteria();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    AppHaptics.light();
    final state = ref.read(searchProvider);
    var temp = (isFrom ? state.fromDate : state.toDate) ?? DateTime.now();

    final picked = await showIosModalSheet<DateTime>(
      context: context,
      builder: (sheetCtx) {
        final brightness = Theme.of(sheetCtx).brightness;
        final accent = AppColors.accent(brightness);
        return SizedBox(
          height: 310,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      child: const Text('Cancel'),
                    ),
                    Expanded(
                      child: Text(
                        isFrom ? 'From Date' : 'To Date',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.headline(brightness),
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(sheetCtx).pop(temp),
                      child: Text(
                        'Done',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: temp,
                  minimumDate: DateTime(2010, 1, 1),
                  maximumDate: DateTime(2028, 12, 31),
                  onDateTimeChanged: (dt) => temp = dt,
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked != null && mounted) {
      if (isFrom) {
        ref.read(searchProvider.notifier).setFromDate(picked);
      } else {
        ref.read(searchProvider.notifier).setToDate(picked);
      }
    }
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
    super.build(context);
    final searchState = ref.watch(searchProvider);
    final results = ref.watch(searchResultsProvider);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;
    final deptChoices = <BbDepartment?>[null, ...BbDepartment.values];
    final highlightTerms = SearchQueryHelper.tokenize(searchState.query);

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
                eyebrow: 'BANGLADESH BANK DIRECTORY',
                title: 'Search',
              ),
            ),
          ),

          // Keyword / Title Real-Time Search Bar + More Filters Button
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
                        controller: _keywordController,
                        placeholder:
                            'Search title, circular no., topic (e.g. CMSME, Master, BRPD 14)',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        backgroundColor: Colors.transparent,
                        style: AppTextStyles.body(brightness),
                        placeholderStyle:
                            AppTextStyles.body(brightness).copyWith(
                          color: AppColors.textTertiary(brightness),
                          fontSize: 14,
                        ),
                        onChanged: _onKeywordChanged,
                        onSubmitted: _submitKeyword,
                        onSuffixTap: () {
                          _debounce?.cancel();
                          _keywordController.clear();
                          ref.read(searchProvider.notifier).setQuery('');
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BouncingTap(
                    onTap: _openFilterSheet,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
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
                        ),
                        boxShadow: searchState.filters.hasAny
                            ? [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.11),
                                  blurRadius: 7,
                                  spreadRadius: 0,
                                  offset: const Offset(0, 1.5),
                                ),
                              ]
                            : const [],
                      ),
                      child: Icon(
                        CupertinoIcons.slider_horizontal_3,
                        size: 20,
                        color: searchState.filters.hasAny
                            ? Colors.white
                            : AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Official bb.org.bd-style iOS Filter Panel
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card(brightness),
                  borderRadius: BorderRadius.circular(20),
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
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              AppHaptics.light();
                              setState(() => _filtersExpanded = !_filtersExpanded);
                            },
                            child: Row(
                              children: [
                                Text(
                                  'DEPARTMENT',
                                  style: AppTextStyles.categoryTag(brightness),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  _filtersExpanded
                                      ? CupertinoIcons.chevron_up
                                      : CupertinoIcons.chevron_down,
                                  size: 12,
                                  color: AppColors.textTertiary(brightness),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (searchState.hasDirectCriteria)
                          GestureDetector(
                            onTap: _resetAll,
                            child: Text(
                              'Reset All',
                              style: AppTextStyles.caption(brightness).copyWith(
                                color: AppColors.negative(brightness),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: !_filtersExpanded
                          ? const SizedBox.shrink()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 34,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: deptChoices.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 6),
                                    itemBuilder: (context, i) {
                                      final dept = deptChoices[i];
                                      final selected =
                                          searchState.selectedDepartment == dept;
                                      final chipColor =
                                          dept?.colorFor(brightness) ?? accent;
                                      return BouncingTap(
                                        onTap: () {
                                          ref
                                              .read(searchProvider.notifier)
                                              .setDepartment(dept);
                                        },
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? chipColor
                                                : AppColors.neutralFill(
                                                    brightness,
                                                  ),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            boxShadow: selected
                                                ? [
                                                    BoxShadow(
                                                      color: chipColor
                                                          .withValues(
                                                        alpha: 0.11,
                                                      ),
                                                      blurRadius: 7,
                                                      offset:
                                                          const Offset(0, 1.5),
                                                    ),
                                                  ]
                                                : const [],
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            dept?.code ?? 'All',
                                            style: AppTextStyles.caption(
                                                    brightness)
                                                .copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: selected
                                                  ? Colors.white
                                                  : AppColors.textPrimary(
                                                      brightness,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Date Range: From Date & To Date pickers
                                Text(
                                  'ISSUE DATE RANGE',
                                  style: AppTextStyles.categoryTag(brightness),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _DateFieldButton(
                                        label: 'From Date',
                                        value: searchState.fromDate != null
                                            ? formatShortDate(
                                                searchState.fromDate!,
                                              )
                                            : null,
                                        onTap: () => _pickDate(isFrom: true),
                                        onClear: () {
                                          AppHaptics.selection();
                                          ref
                                              .read(searchProvider.notifier)
                                              .setFromDate(null);
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _DateFieldButton(
                                        label: 'To Date',
                                        value: searchState.toDate != null
                                            ? formatShortDate(
                                                searchState.toDate!,
                                              )
                                            : null,
                                        onTap: () => _pickDate(isFrom: false),
                                        onClear: () {
                                          AppHaptics.selection();
                                          ref
                                              .read(searchProvider.notifier)
                                              .setToDate(null);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Segmented Scope Switcher (All / Circulars / News)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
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

          // Recent Searches when no criteria are active
          if (!searchState.hasDirectCriteria &&
              searchState.recentSearches.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      'RECENT SEARCHES',
                      style: AppTextStyles.categoryTag(brightness),
                    ),
                    const Spacer(),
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
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: searchState.recentSearches.map((term) {
                    return BouncingTap(
                      onTap: () => _applyChip(term),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.card(brightness),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.border(brightness),
                          ),
                        ),
                        child: Text(
                          term,
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary(brightness),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],

          // Live Results Header
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Text(
                    searchState.hasDirectCriteria ? 'RESULTS' : 'BROWSE ALL',
                    style: AppTextStyles.categoryTag(brightness),
                  ),
                  if (searchState.isSearchingRemote) ...[
                    const SizedBox(width: 8),
                    const CupertinoActivityIndicator(radius: 7),
                  ],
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
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  child: Container(
                    key: const ValueKey('search_empty'),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.card(brightness),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border(brightness)),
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
                          'Try adjusting the department, circular number, or date range.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.callout(brightness),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
              sliver: SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.025),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(
                      '${searchState.selectedDepartment?.code ?? 'ALL'}_${searchState.scope.name}_${results.totalCount}',
                    ),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < results.circulars.length; i++) ...[
                        CircularCard(
                          circular: results.circulars[i],
                          heroTag: 'circ_search_${results.circulars[i].id}',
                          highlightTerms: highlightTerms,
                          onTap: () => pushCircularDetail(
                            context,
                            results.circulars[i],
                            heroTag: 'circ_search_${results.circulars[i].id}',
                          ),
                        ),
                        if (i < results.circulars.length - 1 ||
                            results.articles.isNotEmpty)
                          const SizedBox(height: 12),
                      ],
                      if (results.articles.isNotEmpty) ...[
                        if (searchState.scope == SearchScope.all)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 8),
                            child: Text(
                              'News (${results.articleTotal})',
                              style:
                                  AppTextStyles.subheadline(brightness).copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(brightness),
                              ),
                            ),
                          ),
                        for (int i = 0; i < results.articles.length; i++) ...[
                          NewsCard(
                            article: results.articles[i],
                            heroTag: 'news_search_${results.articles[i].id}',
                            highlightTerms: highlightTerms,
                            onTap: () => pushNewsReader(
                              context,
                              results.articles[i],
                              heroTag: 'news_search_${results.articles[i].id}',
                            ),
                          ),
                          if (i < results.articles.length - 1)
                            const SizedBox(height: 12),
                        ],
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

class _DateFieldButton extends StatelessWidget {
  const _DateFieldButton({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.secondaryCard(brightness),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: value != null
                ? AppColors.accent(brightness).withValues(alpha: 0.45)
                : AppColors.border(brightness),
          ),
        ),
        child: Row(
          children: [
            Icon(
              CupertinoIcons.calendar,
              size: 14,
              color: value != null
                  ? AppColors.accent(brightness)
                  : AppColors.textTertiary(brightness),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                value ?? label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12,
                  fontWeight: value != null ? FontWeight.w600 : FontWeight.w500,
                  color: value != null
                      ? AppColors.textPrimary(brightness)
                      : AppColors.textTertiary(brightness),
                ),
              ),
            ),
            if (value != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  CupertinoIcons.clear_circled_solid,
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
