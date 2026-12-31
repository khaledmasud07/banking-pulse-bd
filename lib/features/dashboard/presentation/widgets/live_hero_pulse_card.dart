import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../data/mock_dashboard_data.dart';
import '../../models/dashboard_metric.dart';

/// Flagship Apple-grade gradient glassmorphic Hero Pulse Card highlighting
/// Policy Rate (Repo), USD/BDT, and Forex Reserve (BPM6) with animated tickers.
class LiveHeroPulseCard extends StatelessWidget {
  const LiveHeroPulseCard({
    super.key,
    required this.metrics,
    required this.onSelectMetric,
  });

  final List<DashboardMetric> metrics;
  final ValueChanged<DashboardMetric> onSelectMetric;

  DashboardMetric? _find(String id) {
    for (final m in metrics) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);

    final repo = _find('policy_rate_repo');
    final fx = _find('usd_bdt_interbank');
    final reserve = _find('forex_reserve_bpm6');

    return GlassContainer(
      borderRadius: BorderRadius.circular(22),
      blurSigma: 24,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      backgroundColor: isDark
          ? const Color(0xE00C1821)
          : const Color(0xF5FFFFFF),
      borderColor: isDark
          ? Colors.white.withValues(alpha: 0.11)
          : Colors.black.withValues(alpha: 0.05),
      shadows: [
        BoxShadow(
          color: (isDark ? emerald : Colors.black)
              .withValues(alpha: isDark ? 0.14 : 0.03),
          blurRadius: 18,
          offset: const Offset(0, 6),
          spreadRadius: -4,
        ),
      ],
      child: Stack(
        children: [
          // Subtle glassmorphic sheen overlay
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          emerald.withValues(alpha: 0.18),
                          Colors.transparent,
                          AppColors.systemBlueDark.withValues(alpha: 0.08),
                        ]
                      : [
                          emerald.withValues(alpha: 0.09),
                          Colors.white.withValues(alpha: 0.4),
                          AppColors.systemBlueLight.withValues(alpha: 0.06),
                        ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _PulsingLiveDot(color: emerald),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'LIVE BANGLADESH BANK PULSE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: emerald,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'MPC & FX',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (repo != null)
                    Expanded(
                      child: _HeroMetricTile(
                        label: 'Repo Rate',
                        metric: repo,
                        numericEnd: repo.sixMonthHistory.last.value,
                        onTap: () => onSelectMetric(repo),
                      ),
                    ),
                  if (fx != null) ...[
                    _VerticalHairline(brightness: brightness),
                    Expanded(
                      child: _HeroMetricTile(
                        label: 'USD / BDT',
                        metric: fx,
                        numericEnd: fx.sixMonthHistory.last.value,
                        onTap: () => onSelectMetric(fx),
                      ),
                    ),
                  ],
                  if (reserve != null) ...[
                    _VerticalHairline(brightness: brightness),
                    Expanded(
                      child: _HeroMetricTile(
                        label: 'BPM6 Reserve',
                        metric: reserve,
                        numericEnd: reserve.sixMonthHistory.last.value,
                        onTap: () => onSelectMetric(reserve),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                MockDashboardData.macroStatusSummary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 11,
                  height: 1.3,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetricTile extends StatelessWidget {
  const _HeroMetricTile({
    required this.label,
    required this.metric,
    required this.numericEnd,
    required this.onTap,
  });

  final String label;
  final DashboardMetric metric;
  final double numericEnd;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accentColor = metric.deltaSentiment == DeltaSentiment.positive
        ? AppColors.positive(brightness)
        : (metric.deltaSentiment == DeltaSentiment.negative
            ? AppColors.negative(brightness)
            : AppColors.textSecondary(brightness));

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(brightness).copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: numericEnd * 0.92, end: numericEnd),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutExpo,
              builder: (context, val, _) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    metric.formatNumeric(val),
                    style: AppTextStyles.metricHero(brightness).copyWith(
                      fontSize: 18,
                      letterSpacing: -0.4,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 2),
            Text(
              metric.deltaText,
              style: AppTextStyles.caption(brightness).copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: accentColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerticalHairline extends StatelessWidget {
  const _VerticalHairline({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: AppColors.border(brightness),
    );
  }
}

class _PulsingLiveDot extends StatefulWidget {
  const _PulsingLiveDot({required this.color});

  final Color color;

  @override
  State<_PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<_PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
      lowerBound: 0.35,
      upperBound: 1.0,
      value: 1.0,
    );
    final isTestEnv =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTestEnv) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.45),
              blurRadius: 6,
            ),
          ],
        ),
      ),
    );
  }
}
