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
import 'widgets/circular_deadline_pulse_pill.dart';
import 'widgets/forex_cross_rates_strip.dart';
import 'widgets/interest_rate_corridor_card.dart';
import 'widgets/live_hero_pulse_card.dart';
import 'widgets/market_pulse_strip.dart';
import 'widgets/metric_detail_sheet.dart';
import 'widgets/mps_target_actual_card.dart';
import 'widgets/sector_liquidity_card.dart';

/// Main Banking Pulse Dashboard with top AI TV Ticker Bar, Live Hero Pulse Card,
/// anti-clutter `Market Pulse | Policy & Sector` segmented view, and pull-to-refresh.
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
    await ref.read(dashboardMetricsProvider.notifier).refresh();
    await ref.read(dashboardTickerProvider.notifier).refresh(forceRefresh: true);
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Market pulse & AI ticker updated',
      icon: CupertinoIcons.checkmark_circle_fill,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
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

          // Top AI Breaking-News Marquee Ticker Bar
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            sliver: SliverToBoxAdapter(
              child: AiTickerBar(items: tickerItems),
            ),
          ),

          // Live Hero Pulse Card (Repo, USD/BDT, BPM6 Reserve)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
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

          // Anti-Clutter Segmented Switcher: Market Pulse | Policy & Sector
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
            sliver: SliverToBoxAdapter(
              child: GlassContainer(
                borderRadius: BorderRadius.circular(14),
                blurSigma: 18,
                padding: const EdgeInsets.all(4),
                backgroundColor: isDark
                    ? const Color(0xCC1C1C1E)
                    : const Color(0xFFE5E5EA),
                borderColor: AppColors.border(brightness),
                shadows: const [],
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<DashboardSegment>(
                    groupValue: segment,
                    thumbColor:
                        isDark ? const Color(0xFF3A3A3C) : Colors.white,
                    backgroundColor: Colors.transparent,
                    onValueChanged: (value) {
                      if (value == null) return;
                      AppHaptics.light();
                      ref.read(dashboardSegmentProvider.notifier).select(value);
                    },
                    children: {
                      for (final seg in DashboardSegment.values)
                        seg: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            seg.label,
                            style: AppTextStyles.subheadline(brightness)
                                .copyWith(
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
          ),

          // Segmented Dashboard Body
          SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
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
              child: segment == DashboardSegment.marketPulse
                  ? _MarketPulseBody(
                      key: const ValueKey('market_pulse'),
                      metrics: allMetrics,
                      bottomSpace: bottomSpace,
                    )
                  : _PolicySectorBody(
                      key: const ValueKey('policy_sector'),
                      metrics: allMetrics,
                      bottomSpace: bottomSpace,
                    ),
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
        // 1. Today's Circular & Deadline Pulse (Slim Top Pill)
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: CircularDeadlinePulsePill(),
        ),

        // 2. Major Forex Cross-Rates Strip (EUR, GBP, JPY, SAR, AED vs BDT)
        ForexCrossRatesStrip(metrics: metrics),
        const SizedBox(height: 10),

        // Daily market movers strip
        MarketPulseStrip(
          metrics: metrics,
          onSelectMetric: (m) => showMetricDetailSheet(context, m),
        ),

        for (int sIdx = 0; sIdx < DashboardSection.values.length; sIdx++) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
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
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
        rows.add(
          BentoMetricCard(
            metric: metric,
            onTap: () => showMetricDetailSheet(context, metric),
          ),
        );
      } else {
        pendingCompact.add(metric);
        if (pendingCompact.length == 2) {
          if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
          flushCompactPair();
        }
      }
    }

    if (pendingCompact.isNotEmpty) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      flushCompactPair();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
