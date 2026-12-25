import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'bouncing_tap.dart';
import 'settings_sheet.dart';

/// Shared iOS large-title header with optional trailing action and Settings button.
class IosScreenHeader extends StatelessWidget {
  const IosScreenHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.categoryTag(brightness).copyWith(
                  color: AppColors.textSecondary(brightness),
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.largeTitle(brightness),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: 'Settings',
          child: BouncingTap(
            onTap: () => showAppSettingsSheet(context),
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
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Icon(
                CupertinoIcons.gear_alt,
                size: 20,
                color: AppColors.textPrimary(brightness),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
