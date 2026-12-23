import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_section_header.dart';
import '../models/dashboard_metric.dart';
import '../providers/dashboard_provider.dart';
import 'widgets/bento_metric_card.dart';
import 'widgets/macro_summary_banner.dart';
import 'widgets/metric_detail_sheet.dart';

/// Main Phase 1 screen: Dynamic Banking Dashboard with Apple-style Bento Grid.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final allMetrics = ref.watch(dashboardMetricsProvider);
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
              8,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'THURSDAY, 24 DEC',
                title: 'Banking Pulse',
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 8),
            sliver: SliverToBoxAdapter(
              child: MacroSummaryBanner(),
            ),
          ),
          for (final section in DashboardSection.values) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
              sliver: SliverToBoxAdapter(
                child: IosSectionHeader(
                  title: section.title,
                  subtitle: section.subtitle,
                  trailing: _SectionCountChip(
                    count: allMetrics
                        .where((m) => m.section == section)
                        .length,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: _BentoSectionGrid(
                  metrics: allMetrics
                      .where((m) => m.section == section)
                      .toList(growable: false),
                ),
              ),
            ),
          ],
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, bottomSpace),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: Text(
                  'Tap any indicator card to explore its 6-month trend.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption(brightness),
                ),
              ),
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
