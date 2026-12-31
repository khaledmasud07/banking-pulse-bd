import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_section_header.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../../core/widgets/staggered_entrance.dart';
import '../models/dashboard_metric.dart';
import '../providers/dashboard_provider.dart';
import 'widgets/ai_ticker_bar.dart';
import 'widgets/bento_metric_card.dart';
import 'widgets/fiscal_policy_view.dart';
import 'widgets/forex_cross_rates_strip.dart';
import 'widgets/interest_rate_corridor_card.dart';
import 'widgets/live_hero_pulse_card.dart';
import 'widgets/market_pulse_strip.dart';
import 'widgets/metric_detail_sheet.dart';
import 'widgets/monetary_policy_view.dart';
import 'widgets/mps_target_actual_card.dart';
import 'widgets/sector_liquidity_card.dart';

/// Main Banking Pulse Dashboard with top AI TV Ticker Bar, Live Hero Pulse Card,
/// 3-segment `Market Pulse | Monetary & Fiscal | Policy & Sector` switcher,
/// and pull-to-refresh.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<void> _handleRefresh(BuildContext context) async {
    AppHaptics.light();
    await Future.wait([
      ref.read(dashboardMetricsProvider.notifier).refresh(),
      ref.read(dashboardTickerProvider.notifier).refresh(forceRefresh: true),
      ref.read(monetaryPoliciesProvider.notifier).refresh(),
      ref.read(fiscalBudgetsProvider.notifier).refresh(),
    ]);
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Market pulse, policy & ticker updated',
      icon: CupertinoIcons.checkmark_circle_fill,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final brightness = Theme.of(context).brightness;
    final allMetrics = ref.watch(dashboardMetricsProvider);
    final tickerItems = ref.watch(dashboardTickerProvider);
    final segment = ref.watch(dashboardSegmentProvider);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;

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
              6,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'THURSDAY, 24 DEC',
                title: 'Banking Pulse',
              ),
            ),
          ),

          CupertinoSliverRefreshControl(
            onRefresh: () => _handleRefresh(context),
          ),

          // Top AI Breaking-News 2-Line Card
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            sliver: SliverToBoxAdapter(
              child: AiTickerBar(items: tickerItems),
            ),
          ),

          // Compact Live Hero Pulse Card (Repo, USD/BDT, BPM6 Reserve)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            sliver: SliverToBoxAdapter(
              child: StaggeredEntrance(
                index: 0,
                child: LiveHeroPulseCard(
                  metrics: allMetrics,
                  onSelectMetric: (m) => showMetricDetailSheet(context, m),
                ),
              ),
            ),
          ),

          // 3-Segment 2-Line Main Switcher: Market Pulse | Monetary & Fiscal | Policy & Sector
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: _ThreeSegmentDashboardSwitcher(
                selected: segment,
                onChanged: (value) {
                  if (value == segment) return;
                  AppHaptics.selection();
                  ref.read(dashboardSegmentProvider.notifier).select(value);
                },
              ),
            ),
          ),

          // Segmented Dashboard Body
          SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutExpo,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.025, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: switch (segment) {
                DashboardSegment.marketPulse => _MarketPulseBody(
                    key: const ValueKey('market_pulse'),
                    metrics: allMetrics,
                    bottomSpace: bottomSpace,
                  ),
                DashboardSegment.monetaryFiscal => _MonetaryFiscalBody(
                    key: const ValueKey('monetary_fiscal'),
                    bottomSpace: bottomSpace,
                  ),
                DashboardSegment.policySector => _PolicySectorBody(
                    key: const ValueKey('policy_sector'),
                    metrics: allMetrics,
                    bottomSpace: bottomSpace,
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketPulseBody extends StatelessWidget {
  const _MarketPulseBody({
    super.key,
    required this.metrics,
    required this.bottomSpace,
  });

  final List<DashboardMetric> metrics;
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. 2-Row Forex Cross-Rates (EUR, GBP, JPY / SAR, AED vs BDT)
        ForexCrossRatesStrip(metrics: metrics),
        const SizedBox(height: 8),

        // 2. 2-Row Daily Market Movers Strip
        MarketPulseStrip(
          metrics: metrics,
          onSelectMetric: (m) => showMetricDetailSheet(context, m),
        ),

        for (int sIdx = 0; sIdx < DashboardSection.values.length; sIdx++) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
            child: IosSectionHeader(
              title: DashboardSection.values[sIdx].title,
              subtitle: DashboardSection.values[sIdx].subtitle,
              trailing: _SectionCountChip(
                count: metrics
                    .where((m) => m.section == DashboardSection.values[sIdx])
                    .length,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StaggeredEntrance(
              index: sIdx + 1,
              child: _BentoSectionGrid(
                metrics: metrics
                    .where((m) => m.section == DashboardSection.values[sIdx])
                    .toList(growable: false),
              ),
            ),
          ),
        ],

        Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, bottomSpace),
          child: Center(
            child: Text(
              'Tap any indicator card to explore its 6-month trend.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(brightness),
            ),
          ),
        ),
      ],
    );
  }
}

class _ThreeSegmentDashboardSwitcher extends StatelessWidget {
  const _ThreeSegmentDashboardSwitcher({
    required this.selected,
    required this.onChanged,
  });

  final DashboardSegment selected;
  final ValueChanged<DashboardSegment> onChanged;

  (Color primary, Color secondary) _paletteFor(
    DashboardSegment seg,
    bool isDark,
  ) {
    return switch (seg) {
      DashboardSegment.marketPulse => (
          isDark ? const Color(0xFF38BDF8) : const Color(0xFF007AFF),
          const Color(0xFF38BDF8),
        ),
      DashboardSegment.monetaryFiscal => (
          isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
          const Color(0xFF10B981),
        ),
      DashboardSegment.policySector => (
          isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
          const Color(0xFF818CF8),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    const segments = DashboardSegment.values;
    final activeIndex = segments.indexOf(selected);
    final (activePrimary, activeSecondary) = _paletteFor(selected, isDark);

    return GlassContainer(
      borderRadius: BorderRadius.circular(17),
      blurSigma: 20,
      padding: const EdgeInsets.all(4.5),
      backgroundColor:
          isDark ? const Color(0xCC17191D) : const Color(0xE8ECEFF5),
      borderColor: AppColors.border(brightness),
      shadows: const [],
      child: SizedBox(
        height: 54,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segmentWidth = constraints.maxWidth / segments.length;
            return Stack(
              children: [
                // Subtle tinted card highlight for all 2 unselected tabs
                Row(
                  children: [
                    for (final seg in segments)
                      Expanded(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: seg == selected ? 0.0 : 1.0,
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 2.5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Color.lerp(
                                      Colors.white.withValues(alpha: 0.06),
                                      _paletteFor(seg, isDark)
                                          .$1
                                          .withValues(alpha: 0.08),
                                      0.35,
                                    )
                                  : Color.lerp(
                                      Colors.white.withValues(alpha: 0.55),
                                      _paletteFor(seg, isDark)
                                          .$1
                                          .withValues(alpha: 0.07),
                                      0.35,
                                    ),
                              borderRadius: BorderRadius.circular(11.5),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.07),
                                width: 0.7,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutExpo,
                  left: activeIndex * segmentWidth,
                  top: 0,
                  bottom: 0,
                  width: segmentWidth,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                activePrimary.withValues(alpha: 0.18),
                                activeSecondary.withValues(alpha: 0.08),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.96),
                                activeSecondary.withValues(alpha: 0.07),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: activePrimary.withValues(
                          alpha: isDark ? 0.36 : 0.28,
                        ),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: activePrimary.withValues(
                            alpha: isDark ? 0.11 : 0.10,
                          ),
                          blurRadius: 8,
                          spreadRadius: 0,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final seg in segments)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(seg),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              style: AppTextStyles.subheadline(brightness)
                                  .copyWith(
                                fontSize: 12.5,
                                height: 1.18,
                                fontWeight: seg == selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: seg == selected
                                    ? _paletteFor(seg, isDark).$1
                                    : Color.lerp(
                                        AppColors.textPrimary(brightness),
                                        _paletteFor(seg, isDark).$1,
                                        0.24,
                                      ),
                              ),
                              child: Text(
                                seg.label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                softWrap: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MonetaryFiscalBody extends ConsumerWidget {
  const _MonetaryFiscalBody({
    super.key,
    required this.bottomSpace,
  });

  final double bottomSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final subTab = ref.watch(monetaryFiscalSubTabProvider);
    final emerald = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final indigo = isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
    final activeColor =
        subTab == MonetaryFiscalSubTab.monetary ? emerald : indigo;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 2, 16, bottomSpace),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sleek iOS luminous pill sub-toggle: Monetary Policy (BB) | Fiscal Policy (MoF)
          GlassContainer(
            borderRadius: BorderRadius.circular(14),
            blurSigma: 16,
            padding: const EdgeInsets.all(4),
            backgroundColor:
                isDark ? const Color(0xFF17191D) : const Color(0xFFECEFF5),
            borderColor: AppColors.border(brightness),
            shadows: const [],
            child: LayoutBuilder(
              builder: (context, constraints) {
                const subTabs = MonetaryFiscalSubTab.values;
                final pillWidth = constraints.maxWidth / subTabs.length;
                final activeIdx = subTabs.indexOf(subTab);
                return SizedBox(
                  height: 39,
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutExpo,
                        left: activeIdx * pillWidth,
                        top: 0,
                        bottom: 0,
                        width: pillWidth,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [
                                      activeColor.withValues(alpha: 0.18),
                                      activeColor.withValues(alpha: 0.08),
                                    ]
                                  : [
                                      Colors.white,
                                      activeColor.withValues(alpha: 0.06),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: activeColor.withValues(
                                alpha: isDark ? 0.36 : 0.26,
                              ),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: activeColor.withValues(
                                  alpha: isDark ? 0.11 : 0.09,
                                ),
                                blurRadius: 8,
                                spreadRadius: 0,
                                offset: const Offset(0, 1.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final tab in subTabs)
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (tab == subTab) return;
                                  AppHaptics.selection();
                                  ref
                                      .read(
                                        monetaryFiscalSubTabProvider.notifier,
                                      )
                                      .select(tab);
                                },
                                child: Center(
                                  child: Text(
                                    tab.label,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.subheadline(brightness)
                                        .copyWith(
                                      fontSize: 12.2,
                                      fontWeight: tab == subTab
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: tab == subTab
                                          ? activeColor
                                          : AppColors.textSecondary(brightness),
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
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutExpo,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.03, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: subTab == MonetaryFiscalSubTab.monetary
                ? const MonetaryPolicyView(key: ValueKey('mps_sub_view'))
                : const FiscalPolicyView(key: ValueKey('fiscal_sub_view')),
          ),
        ],
      ),
    );
  }
}

class _PolicySectorBody extends StatelessWidget {
  const _PolicySectorBody({
    super.key,
    required this.metrics,
    required this.bottomSpace,
  });

  final List<DashboardMetric> metrics;
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 2, 16, bottomSpace),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const IosSectionHeader(
            title: 'Monetary Corridor & Liquidity',
            subtitle: 'Policy corridor position, MPS progress, and ADR buffers',
          ),
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 0,
            child: InterestRateCorridorCard(metrics: metrics),
          ),
          const SizedBox(height: 14),
          StaggeredEntrance(
            index: 1,
            child: MpsTargetActualCard(metrics: metrics),
          ),
          const SizedBox(height: 14),
          const StaggeredEntrance(
            index: 2,
            child: SectorLiquidityCard(),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'Benchmarked against Bangladesh Bank MPS FY27 & DOS norms.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCountChip extends StatelessWidget {
  const _SectionCountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.neutralFill(brightness),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count metrics',
        style: AppTextStyles.caption(brightness).copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary(brightness),
        ),
      ),
    );
  }
}

/// Renders an Apple-style Bento grid mixing full-width hero cards and paired columns.
class _BentoSectionGrid extends StatelessWidget {
  const _BentoSectionGrid({required this.metrics});

  final List<DashboardMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    final pendingCompact = <DashboardMetric>[];

    void flushCompactPair() {
      if (pendingCompact.isEmpty) return;
      if (pendingCompact.length == 1) {
        final metric = pendingCompact.first;
        rows.add(
          BentoMetricCard(
            metric: metric,
            onTap: () => showMetricDetailSheet(context, metric),
          ),
        );
      } else {
        final left = pendingCompact[0];
        final right = pendingCompact[1];
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: BentoMetricCard(
                    metric: left,
                    onTap: () => showMetricDetailSheet(context, left),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BentoMetricCard(
                    metric: right,
                    onTap: () => showMetricDetailSheet(context, right),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      pendingCompact.clear();
    }

    for (final metric in metrics) {
      if (metric.isWide) {
        flushCompactPair();
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
        rows.add(
          BentoMetricCard(
            metric: metric,
            onTap: () => showMetricDetailSheet(context, metric),
          ),
        );
      } else {
        pendingCompact.add(metric);
        if (pendingCompact.length == 2) {
          if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
          flushCompactPair();
        }
      }
    }

    if (pendingCompact.isNotEmpty) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      flushCompactPair();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
