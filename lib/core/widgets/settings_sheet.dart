import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/haptics.dart';
import 'ios_modal_sheet.dart';

/// Opens the global Appearance & Text Size settings sheet.
Future<void> showAppSettingsSheet(BuildContext context) {
  AppHaptics.light();
  return showIosModalSheet(
    context: context,
    builder: (_) => const _SettingsSheetBody(),
  );
}

class _SettingsSheetBody extends ConsumerWidget {
  const _SettingsSheetBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Display & Reading',
                      style: AppTextStyles.title2(brightness),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Customize theme and typography for long desk sessions.',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  AppHaptics.light();
                  Navigator.of(context).pop();
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.neutralFill(brightness),
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(32, 32),
                ),
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 16,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Appearance Section
          _GroupContainer(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      _IconBadge(
                        icon: isDark
                            ? CupertinoIcons.moon_stars_fill
                            : CupertinoIcons.sun_max_fill,
                        color: isDark
                            ? AppColors.systemIndigoDark
                            : AppColors.systemOrangeLight,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'True Dark Mode',
                              style: AppTextStyles.headline(brightness),
                            ),
                            Text(
                              isDark ? 'OLED #000000 enabled' : 'iOS Light #F2F2F7',
                              style: AppTextStyles.caption(brightness),
                            ),
                          ],
                        ),
                      ),
                      CupertinoSwitch(
                        value: isDark,
                        activeTrackColor: AppColors.brandEmerald(brightness),
                        onChanged: (value) {
                          AppHaptics.light();
                          notifier.toggleDarkMode(isDark: value);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Theme Mode quick selector
          Text(
            'THEME MODE',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<ThemeMode>(
              groupValue: settings.themeMode,
              thumbColor: isDark
                  ? const Color(0xFF3A3A3C)
                  : Colors.white,
              backgroundColor: AppColors.neutralFill(brightness),
              onValueChanged: (mode) {
                if (mode == null) return;
                AppHaptics.light();
                notifier.setThemeMode(mode);
              },
              children: {
                ThemeMode.light: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Light',
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                ThemeMode.dark: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Dark',
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
                ThemeMode.system: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Auto',
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              },
            ),
          ),

          const SizedBox(height: 20),

          // Dynamic Font Size selector
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TEXT SIZE',
                style: AppTextStyles.categoryTag(brightness),
              ),
              Text(
                '${(settings.fontScale.factor * 100).round()}% scale',
                style: AppTextStyles.caption(brightness),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<AppFontScale>(
              groupValue: settings.fontScale,
              thumbColor: isDark
                  ? const Color(0xFF3A3A3C)
                  : Colors.white,
              backgroundColor: AppColors.neutralFill(brightness),
              onValueChanged: (scale) {
                if (scale == null) return;
                AppHaptics.light();
                notifier.setFontScale(scale);
              },
              children: {
                for (final scale in AppFontScale.values)
                  scale: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      scale.label,
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
              },
            ),
          ),
          const SizedBox(height: 14),

          // Live reading preview
          _GroupContainer(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'PREVIEW',
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: AppColors.accent(brightness),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      settings.fontScale.label,
                      style: AppTextStyles.caption(brightness),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'BRPD Circular No. 14 · Repo Rate 10.00%',
                  style: AppTextStyles.headline(brightness),
                ),
                const SizedBox(height: 3),
                Text(
                  'Scheduled banks are advised to maintain CRR/SLR buffers in line with prevailing MPC guidance.',
                  style: AppTextStyles.callout(brightness),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                CupertinoIcons.info_circle,
                size: 14,
                color: AppColors.textTertiary(brightness),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Phase 1 Shell · Bangladesh Bank mock dataset ready for Supabase/API swap.',
                  style: AppTextStyles.caption(brightness),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupContainer extends StatelessWidget {
  const _GroupContainer({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.secondaryCard(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(brightness), width: 1),
      ),
      child: child,
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
