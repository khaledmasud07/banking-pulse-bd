import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../features/circulars/models/circular_model.dart';
import '../../features/saved/providers/offline_cache_provider.dart';
import '../providers/app_settings_provider.dart';
import '../providers/notification_preferences_provider.dart';
import '../services/circular_notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/haptics.dart';
import 'bouncing_tap.dart';
import 'ios_modal_sheet.dart';
import 'ios_toast.dart';

/// Opens the global Display, Reading & Circular Notification Settings sheet.
Future<void> showAppSettingsSheet(BuildContext context) {
  AppHaptics.light();
  return showIosModalSheet(
    context: context,
    builder: (_) => const _SettingsSheetBody(),
  );
}

class _SettingsSheetBody extends ConsumerStatefulWidget {
  const _SettingsSheetBody();

  @override
  ConsumerState<_SettingsSheetBody> createState() => _SettingsSheetBodyState();
}

class _SettingsSheetBodyState extends ConsumerState<_SettingsSheetBody> {
  final TextEditingController _keywordController = TextEditingController();
  late final Future<PackageInfo?> _packageInfoFuture = _loadPackageInfo();

  static const List<String> _suggestedKeywords = ['NPL', 'LC', 'SME', 'Repo'];

  Future<PackageInfo?> _loadPackageInfo() async {
    try {
      return await PackageInfo.fromPlatform();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  void _addKeyword(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    AppHaptics.light();
    ref.read(notificationPreferencesProvider.notifier).addKeyword(trimmed);
    _keywordController.clear();
  }

  Future<void> _confirmClearAllPdfs(BuildContext context) async {
    AppHaptics.light();
    final cacheState = ref.read(offlineCacheProvider);
    if (cacheState.items.isEmpty) {
      showIosToast(
        context,
        message: 'Offline PDF cache is already empty',
        icon: CupertinoIcons.info_circle,
      );
      return;
    }

    await showCupertinoDialog<void>(
      context: context,
      builder: (dialogCtx) => CupertinoAlertDialog(
        title: const Text('Clear all offline PDFs?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'This removes ${cacheState.items.length} cached PDF${cacheState.items.length == 1 ? '' : 's'} (${cacheState.formattedTotalStorage}) from device storage. Your bookmarks and notes remain intact.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              AppHaptics.medium();
              await ref.read(offlineCacheProvider.notifier).clearAll();
              if (!context.mounted) return;
              showIosToast(
                context,
                message: 'Offline PDF cache cleared',
                icon: CupertinoIcons.trash,
              );
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final notifPrefs = ref.watch(notificationPreferencesProvider);
    final notifNotifier = ref.read(notificationPreferencesProvider.notifier);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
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
                      'Customize theme, typography, and circular alert filters.',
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
                        activeTrackColor: emerald,
                        onChanged: (value) {
                          AppHaptics.light();
                          notifier.toggleDarkMode(isDark: value);
                        },
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 62,
                  color: AppColors.border(brightness),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      _IconBadge(
                        icon: CupertinoIcons.shield_lefthalf_fill,
                        color: emerald,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Block Ads in News WebView',
                              style: AppTextStyles.headline(brightness),
                            ),
                            Text(
                              settings.blockWebViewAds
                                  ? 'Hiding banners, trackers & popups'
                                  : 'Disabled · showing full page scripts',
                              style: AppTextStyles.caption(brightness),
                            ),
                          ],
                        ),
                      ),
                      CupertinoSwitch(
                        value: settings.blockWebViewAds,
                        activeTrackColor: emerald,
                        onChanged: (value) {
                          AppHaptics.light();
                          notifier.setWebViewAdBlocker(enabled: value);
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
              thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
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
              thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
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

          const SizedBox(height: 24),

          // Smart Circular Notifications & Watchlist
          Text(
            'CIRCULAR ALERTS & WATCHLIST',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 8),
          _GroupContainer(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _IconBadge(
                      icon: CupertinoIcons.bell_fill,
                      color: emerald,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Circular Alerts',
                            style: AppTextStyles.headline(brightness),
                          ),
                          Text(
                            notifPrefs.alertsEnabled
                                ? (notifPrefs.isAllDepartments
                                    ? 'Active for ALL departments'
                                    : '${notifPrefs.selectedDepartments.length} selected department(s)')
                                : 'Notifications paused',
                            style: AppTextStyles.caption(brightness),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: notifPrefs.alertsEnabled,
                      activeTrackColor: emerald,
                      onChanged: (value) {
                        AppHaptics.light();
                        notifNotifier.setAlertsEnabled(value);
                      },
                    ),
                  ],
                ),

                if (notifPrefs.alertsEnabled) ...[
                  const SizedBox(height: 14),
                  Text(
                    'DEPARTMENTS',
                    style: AppTextStyles.categoryTag(brightness),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      BouncingTap(
                        onTap: notifNotifier.selectAllDepartments,
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: notifPrefs.isAllDepartments
                                ? accent
                                : AppColors.card(brightness),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: notifPrefs.isAllDepartments
                                  ? accent
                                  : AppColors.border(brightness),
                            ),
                          ),
                          child: Text(
                            'All',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w700,
                              color: notifPrefs.isAllDepartments
                                  ? Colors.white
                                  : AppColors.textPrimary(brightness),
                            ),
                          ),
                        ),
                      ),
                      for (final dept in BbDepartment.values)
                        BouncingTap(
                          onTap: () => notifNotifier.toggleDepartment(dept),
                          borderRadius: BorderRadius.circular(999),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: notifPrefs.selectedDepartments
                                      .contains(dept)
                                  ? dept.colorFor(brightness)
                                  : AppColors.card(brightness),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: notifPrefs.selectedDepartments
                                        .contains(dept)
                                    ? dept.colorFor(brightness)
                                    : AppColors.border(brightness),
                              ),
                            ),
                            child: Text(
                              dept.code,
                              style: AppTextStyles.caption(brightness).copyWith(
                                fontWeight: FontWeight.w700,
                                color: notifPrefs.selectedDepartments
                                        .contains(dept)
                                    ? Colors.white
                                    : AppColors.textPrimary(brightness),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Text(
                    'KEYWORD WATCHLIST (OPTIONAL)',
                    style: AppTextStyles.categoryTag(brightness),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: CupertinoTextField(
                          controller: _keywordController,
                          placeholder: 'Add keyword (e.g. NPL, LC, Repo)',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.card(brightness),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AppColors.border(brightness),
                            ),
                          ),
                          style: AppTextStyles.subheadline(brightness).copyWith(
                            color: AppColors.textPrimary(brightness),
                          ),
                          onSubmitted: _addKeyword,
                        ),
                      ),
                      const SizedBox(width: 8),
                      BouncingTap(
                        onTap: () => _addKeyword(_keywordController.text),
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Text(
                            'Add',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final kw in notifPrefs.keywords)
                        BouncingTap(
                          onTap: () => notifNotifier.removeKeyword(kw),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: emerald.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: emerald.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  kw,
                                  style:
                                      AppTextStyles.caption(brightness).copyWith(
                                    color: emerald,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  CupertinoIcons.xmark,
                                  size: 11,
                                  color: emerald,
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final preset in _suggestedKeywords)
                        if (!notifPrefs.keywords.any(
                          (k) => k.toLowerCase() == preset.toLowerCase(),
                        ))
                          BouncingTap(
                            onTap: () => _addKeyword(preset),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.card(brightness),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.border(brightness),
                                ),
                              ),
                              child: Text(
                                '+ $preset',
                                style: AppTextStyles.caption(brightness),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: emerald,
                    borderRadius: BorderRadius.circular(13),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    onPressed: () async {
                      AppHaptics.light();
                      final sample = await CircularNotificationService.instance
                          .sendTestAlert(notifPrefs);
                      if (!context.mounted) return;
                      showIosToast(
                        context,
                        message:
                            'Test alert: [${sample.department.code}] ${sample.circularNumber}',
                        icon: CupertinoIcons.bell_fill,
                      );
                    },
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          CupertinoIcons.bell_circle_fill,
                          size: 17,
                          color: Colors.white,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Send Test Alert',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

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
                        color: accent,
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

          // Advanced / Storage & Cache Management
          _GroupContainer(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADVANCED / STORAGE',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 10),
                Consumer(
                  builder: (context, innerRef, _) {
                    final cacheState = innerRef.watch(offlineCacheProvider);
                    return Row(
                      children: [
                        _IconBadge(
                          icon: CupertinoIcons.tray_full,
                          color: accent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Offline PDF Storage',
                                style: AppTextStyles.subheadline(brightness)
                                    .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(brightness),
                                ),
                              ),
                              Text(
                                '${cacheState.formattedTotalStorage} · ${cacheState.items.length} offline PDF${cacheState.items.length == 1 ? '' : 's'}',
                                style: AppTextStyles.caption(brightness),
                              ),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          onPressed: () => _confirmClearAllPdfs(context),
                          child: Text(
                            'Clear Cache',
                            style: AppTextStyles.caption(brightness).copyWith(
                              color: AppColors.negative(brightness),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          FutureBuilder<PackageInfo?>(
            future: _packageInfoFuture,
            builder: (context, snapshot) {
              final info = snapshot.data;
              final versionLabel = info != null
                  ? 'BB Pulse · v${info.version} (Build ${info.buildNumber})'
                  : 'BB Pulse · Official Release Build';
              return Center(
                child: Text(
                  versionLabel,
                  style: AppTextStyles.caption(brightness).copyWith(
                    color: AppColors.textTertiary(brightness),
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              );
            },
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
