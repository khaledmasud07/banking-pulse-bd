import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../models/dashboard_metric.dart';

/// Resolves semantic foreground and pill fill colors for a metric sentiment.
(Color fg, Color bg) resolveSentimentColors(
  Brightness brightness,
  DeltaSentiment sentiment,
) {
  return switch (sentiment) {
    DeltaSentiment.positive => (
        AppColors.positive(brightness),
        AppColors.positiveFill(brightness),
      ),
    DeltaSentiment.negative => (
        AppColors.negative(brightness),
        AppColors.negativeFill(brightness),
      ),
    DeltaSentiment.neutral => (
        AppColors.textSecondary(brightness),
        AppColors.neutralFill(brightness),
      ),
  };
}

/// Color-coded iOS pill showing directional arrow (↑/↓/→) and delta value.
class DeltaBadge extends StatelessWidget {
  const DeltaBadge({
    super.key,
    required this.deltaText,
    required this.direction,
    required this.sentiment,
    this.compact = false,
  });

  final String deltaText;
  final DeltaDirection direction;
  final DeltaSentiment sentiment;
  final bool compact;

  String get _arrow => switch (direction) {
        DeltaDirection.up => '↑',
        DeltaDirection.down => '↓',
        DeltaDirection.flat => '—',
      };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final (fg, bg) = resolveSentimentColors(brightness, sentiment);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _arrow,
            style: AppTextStyles.delta(fg).copyWith(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 2.5),
          Flexible(
            child: Text(
              deltaText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.delta(fg).copyWith(
                fontSize: compact ? 10.5 : 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle pill displaying the freshness of the indicator (e.g. Today, Nov 2026).
class UpdatedBadge extends StatelessWidget {
  const UpdatedBadge({
    super.key,
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.neutralFill(brightness),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.caption(brightness).copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary(brightness),
        ),
      ),
    );
  }
}
