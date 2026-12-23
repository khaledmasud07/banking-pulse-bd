import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'settings_sheet.dart';

/// Shared iOS large-title header with top-right Settings button.
class IosScreenHeader extends StatelessWidget {
  const IosScreenHeader({
    super.key,
    required this.eyebrow,
    required this.title,
  });

  final String eyebrow;
  final String title;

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
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'Settings',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => showAppSettingsSheet(context),
              borderRadius: BorderRadius.circular(999),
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
        ),
      ],
    );
  }
}
