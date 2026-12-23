import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../data/mock_circulars_data.dart';
import '../../models/circular_model.dart';

/// Vertical iOS-style Policy History & Amendments timeline connecting related circulars.
class PolicyTimeline extends StatelessWidget {
  const PolicyTimeline({
    super.key,
    required this.currentCircularId,
    required this.nodes,
    required this.onOpenCircular,
  });

  final String currentCircularId;
  final List<AmendmentNode> nodes;
  final ValueChanged<CircularModel> onOpenCircular;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border(brightness), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.arrow_branch,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Policy History & Amendments',
                  style: AppTextStyles.headline(brightness),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.neutralFill(brightness),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${nodes.length} versions',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < nodes.length; i++)
            _TimelineRow(
              node: nodes[i],
              isFirst: i == 0,
              isLast: i == nodes.length - 1,
              isViewing: nodes[i].circularId == currentCircularId,
              accent: accent,
              emerald: emerald,
              isDark: isDark,
              onTap: () {
                if (nodes[i].circularId == currentCircularId) return;
                final target = MockCircularsData.findById(nodes[i].circularId);
                if (target != null) {
                  AppHaptics.light();
                  onOpenCircular(target);
                }
              },
            ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.node,
    required this.isFirst,
    required this.isLast,
    required this.isViewing,
    required this.accent,
    required this.emerald,
    required this.isDark,
    required this.onTap,
  });

  final AmendmentNode node;
  final bool isFirst;
  final bool isLast;
  final bool isViewing;
  final Color accent;
  final Color emerald;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dotColor = isViewing
        ? emerald
        : (node.stageLabel.contains('Superseded')
            ? AppColors.textTertiary(brightness)
            : accent);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline connector column
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 12,
                  color: isFirst
                      ? Colors.transparent
                      : AppColors.border(brightness),
                ),
                Container(
                  width: isViewing ? 14 : 10,
                  height: isViewing ? 14 : 10,
                  decoration: BoxDecoration(
                    color: isViewing ? dotColor : AppColors.card(brightness),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotColor,
                      width: isViewing ? 3 : 2.2,
                    ),
                    boxShadow: isViewing
                        ? [
                            BoxShadow(
                              color: dotColor.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast
                        ? Colors.transparent
                        : AppColors.border(brightness),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Node content card
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isViewing ? null : onTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isViewing
                          ? emerald.withValues(alpha: isDark ? 0.14 : 0.08)
                          : AppColors.secondaryCard(brightness),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isViewing
                            ? emerald.withValues(alpha: isDark ? 0.35 : 0.28)
                            : AppColors.border(brightness),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    node.stageLabel.toUpperCase(),
                                    style: AppTextStyles.categoryTag(brightness)
                                        .copyWith(color: dotColor),
                                  ),
                                  if (isViewing) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      '· Viewing',
                                      style: AppTextStyles.caption(brightness)
                                          .copyWith(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: emerald,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                node.circularNumber,
                                style: AppTextStyles.subheadline(brightness)
                                    .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(brightness),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                node.note,
                                style: AppTextStyles.caption(brightness)
                                    .copyWith(
                                  color: AppColors.textSecondary(brightness),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isViewing) ...[
                          const SizedBox(width: 6),
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 14,
                            color: AppColors.textTertiary(brightness),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
