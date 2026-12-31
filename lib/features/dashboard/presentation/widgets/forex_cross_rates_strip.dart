import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/dashboard_metric.dart';

class _FxCrossSpec {
  const _FxCrossSpec({
    required this.code,
    required this.flag,
    required this.usdRatio,
    required this.deltaPercent,
    this.decimals = 2,
  });

  final String code;
  final String flag;
  final double usdRatio;
  final double deltaPercent;
  final int decimals;
}

/// Compact horizontally scrollable pill strip showing EUR, GBP, JPY, SAR, and
/// AED cross-rates against BDT scaled dynamically from USD/BDT.
class ForexCrossRatesStrip extends StatelessWidget {
  const ForexCrossRatesStrip({
    super.key,
    required this.metrics,
  });

  final List<DashboardMetric> metrics;

  static const List<_FxCrossSpec> _specs = [
    _FxCrossSpec(code: 'EUR', flag: '🇪🇺', usdRatio: 1.045, deltaPercent: -0.18),
    _FxCrossSpec(code: 'GBP', flag: '🇬🇧', usdRatio: 1.252, deltaPercent: 0.24),
    _FxCrossSpec(
      code: 'JPY',
      flag: '🇯🇵',
      usdRatio: 0.0065,
      deltaPercent: -0.32,
      decimals: 2,
    ),
    _FxCrossSpec(code: 'SAR', flag: '🇸🇦', usdRatio: 0.2663, deltaPercent: 0.04),
    _FxCrossSpec(code: 'AED', flag: '🇦🇪', usdRatio: 0.2723, deltaPercent: 0.02),
  ];

  double _usdBdtRate() {
    for (final m in metrics) {
      if (m.id == 'usd_bdt_interbank') {
        final parsed = double.tryParse(
          m.value.replaceAll(RegExp(r'[^0-9.]'), ''),
        );
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return 120.0;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final usdBdt = _usdBdtRate();

    Widget buildChip(_FxCrossSpec spec) {
      final rate = usdBdt * spec.usdRatio;
      final isUp = spec.deltaPercent >= 0;
      final deltaColor = isUp
          ? AppColors.positive(brightness)
          : AppColors.negative(brightness);
      final arrow = isUp ? '▲' : '▼';
      final deltaText = '${spec.deltaPercent.abs().toStringAsFixed(2)}%';

      return BouncingTap(
        onTap: () => showIosToast(
          context,
          message:
              '${spec.code}/BDT ৳${rate.toStringAsFixed(spec.decimals)} ($arrow $deltaText)',
        ),
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 39,
          constraints: const BoxConstraints(minWidth: 164),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: AppColors.card(brightness),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.black.withValues(alpha: 0.06),
              width: 0.6,
            ),
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(spec.flag, style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                '${spec.code}/BDT',
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '৳${rate.toStringAsFixed(spec.decimals)}',
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(brightness),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$arrow$deltaText',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: deltaColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              buildChip(_specs[0]),
              const SizedBox(width: 8),
              buildChip(_specs[1]),
              const SizedBox(width: 8),
              buildChip(_specs[2]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              buildChip(_specs[3]),
              const SizedBox(width: 8),
              buildChip(_specs[4]),
            ],
          ),
        ],
      ),
    );
  }
}
