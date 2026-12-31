import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/apk_share_helper.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/mailto_launcher.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_toast.dart';
import 'bank_holiday_screen.dart';
import 'bookmarks_screen.dart';
import 'portal_webview_screen.dart';

/// More Tab hosting Bookmarks, Bank Holiday Calendar, Official BB Portals,
/// Share App, Executive Creator profile, Feedback Box, and dynamic version footer.
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _feedbackController = TextEditingController();
  late final Future<PackageInfo?> _packageInfoFuture = _loadPackageInfo();
  bool _isPreparingApkShare = false;

  static const List<({String title, String subtitle, String url, IconData icon})>
      _officialPortals = [
    (
      title: 'Bangladesh Bank Website',
      subtitle: 'www.bb.org.bd',
      url: 'https://www.bb.org.bd',
      icon: CupertinoIcons.globe,
    ),
    (
      title: 'CIB Online Portal',
      subtitle: 'cib.bb.org.bd',
      url: 'https://cib.bb.org.bd',
      icon: CupertinoIcons.shield_lefthalf_fill,
    ),
    (
      title: 'Online Foreign Exchange (FX)',
      subtitle: 'FX & Monetary Economic Data',
      url: 'https://www.bb.org.bd/en/index.php/econdata/exchangerate',
      icon: CupertinoIcons.money_dollar_circle,
    ),
    (
      title: 'Daily Rate of Exchange',
      subtitle: 'Interbank BDT Exchange Rates',
      url: 'https://www.bb.org.bd/en/index.php/econdata/exchangerate',
      icon: CupertinoIcons.chart_bar_alt_fill,
    ),
  ];

  @override
  bool get wantKeepAlive => true;

  Future<PackageInfo?> _loadPackageInfo() async {
    try {
      return await PackageInfo.fromPlatform();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  void _openBookmarks() {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => const BookmarksScreen(),
      ),
    );
  }

  void _openHolidayCalendar() {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => const BankHolidayScreen(),
      ),
    );
  }

  Future<void> _shareApp() async {
    if (_isPreparingApkShare) return;
    AppHaptics.light();
    setState(() => _isPreparingApkShare = true);
    try {
      final shared = await ApkShareHelper.shareAppApk();
      if (!mounted) return;
      if (!shared) {
        showIosToast(
          context,
          message: 'App invite copied to clipboard',
          icon: CupertinoIcons.doc_on_clipboard,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPreparingApkShare = false);
      }
    }
  }

  Future<void> _sendFeedback() async {
    AppHaptics.light();
    final msg = _feedbackController.text.trim();
    if (msg.isEmpty) {
      showIosToast(
        context,
        message: 'Please enter a brief suggestion or complaint first',
        icon: CupertinoIcons.info_circle,
      );
      return;
    }

    final launched = await MailtoLauncher.launchFeedbackEmail(message: msg);
    if (!mounted) return;
    if (launched) {
      showIosToast(
        context,
        message: 'Opening email composer...',
        icon: CupertinoIcons.mail_solid,
      );
      return;
    }

    await Clipboard.setData(
      ClipboardData(
        text:
            'To: ${MailtoLauncher.feedbackEmail}\nSubject: ${MailtoLauncher.defaultSubject}\n\n$msg',
      ),
    );
    if (!mounted) return;
    showIosToast(
      context,
      message: 'Copied feedback & email to clipboard',
      icon: CupertinoIcons.doc_on_clipboard,
    );
  }

  Future<void> _copyEmail() async {
    AppHaptics.light();
    await Clipboard.setData(
      const ClipboardData(text: MailtoLauncher.feedbackEmail),
    );
    if (!mounted) return;
    showIosToast(
      context,
      message: 'Copied ${MailtoLauncher.feedbackEmail}',
      icon: CupertinoIcons.checkmark_circle_fill,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final bookmarks = ref.watch(bookmarksProvider);
    final totalSaved = bookmarks.totalCount;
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
              14,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'LIBRARY & PROFILE',
                title: 'More',
              ),
            ),
          ),

          // 1. Highlighted Creator Profile Card at very top under More header
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            sliver: SliverToBoxAdapter(
              child: _CreatorDetailsCard(brightness: brightness),
            ),
          ),

          // 2. Library & Utilities: Bookmarks, Bank Holiday Calendar & Share App
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            sliver: SliverToBoxAdapter(
              child: GlassContainer(
                borderRadius: BorderRadius.circular(22),
                blurSigma: 20,
                padding: EdgeInsets.zero,
                backgroundColor:
                    isDark ? const Color(0xCC1C1C1E) : const Color(0xE6FFFFFF),
                borderColor: AppColors.border(brightness),
                shadows: isDark
                    ? const []
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                          spreadRadius: -4,
                        ),
                      ],
                child: Column(
                  children: [
                    _GroupedMenuTile(
                      brightness: brightness,
                      icon: CupertinoIcons.bookmark_fill,
                      iconColor: accent,
                      title: 'Bookmarks',
                      subtitle: 'Saved circulars and news briefings',
                      trailingBadge: '$totalSaved saved',
                      onTap: _openBookmarks,
                    ),
                    Divider(
                      height: 1,
                      indent: 66,
                      color: AppColors.border(brightness),
                    ),
                    _GroupedMenuTile(
                      brightness: brightness,
                      icon: CupertinoIcons.calendar,
                      iconColor: emerald,
                      title: 'Bank Holiday Calendar',
                      subtitle: 'Official Bangladesh Bank holidays',
                      onTap: _openHolidayCalendar,
                    ),
                    Divider(
                      height: 1,
                      indent: 66,
                      color: AppColors.border(brightness),
                    ),
                    _GroupedMenuTile(
                      brightness: brightness,
                      icon: CupertinoIcons.share,
                      iconColor: isDark
                          ? AppColors.systemIndigoDark
                          : AppColors.systemIndigoLight,
                      title: 'Share App with Colleagues',
                      subtitle: _isPreparingApkShare
                          ? 'Preparing official APK file...'
                          : 'Share installer APK & intro directly',
                      isLoading: _isPreparingApkShare,
                      onTap: _shareApp,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Official BB Portals Section
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'OFFICIAL PORTALS',
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ),
                  GlassContainer(
                    borderRadius: BorderRadius.circular(22),
                    blurSigma: 20,
                    padding: EdgeInsets.zero,
                    backgroundColor: isDark
                        ? const Color(0xCC1C1C1E)
                        : const Color(0xE6FFFFFF),
                    borderColor: AppColors.border(brightness),
                    shadows: isDark
                        ? const []
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                              spreadRadius: -4,
                            ),
                          ],
                    child: Column(
                      children: [
                        for (int i = 0; i < _officialPortals.length; i++) ...[
                          _GroupedMenuTile(
                            brightness: brightness,
                            icon: _officialPortals[i].icon,
                            iconColor: emerald,
                            title: _officialPortals[i].title,
                            subtitle: _officialPortals[i].subtitle,
                            onTap: () => pushPortalWebView(
                              context,
                              title: _officialPortals[i].title,
                              url: _officialPortals[i].url,
                            ),
                          ),
                          if (i < _officialPortals.length - 1)
                            Divider(
                              height: 1,
                              indent: 66,
                              color: AppColors.border(brightness),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. Suggestion / Complaint Box + App Version & Data Source Footer
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FeedbackBoxCard(
                    brightness: brightness,
                    controller: _feedbackController,
                    onSend: _sendFeedback,
                    onCopyEmail: _copyEmail,
                  ),
                  const SizedBox(height: 20),
                  FutureBuilder<PackageInfo?>(
                    future: _packageInfoFuture,
                    builder: (context, snapshot) {
                      final info = snapshot.data;
                      final footer = info != null
                          ? 'Data Source: bb.org.bd · v${info.version} (Build ${info.buildNumber})'
                          : 'Data Source: bb.org.bd';
                      return Center(
                        child: Text(
                          footer,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textTertiary(brightness),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupedMenuTile extends StatelessWidget {
  const _GroupedMenuTile({
    required this.brightness,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingBadge,
    this.isLoading = false,
  });

  final Brightness brightness;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingBadge;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    iconColor.withValues(alpha: isDark ? 0.30 : 0.18),
                    iconColor.withValues(alpha: isDark ? 0.16 : 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: iconColor.withValues(alpha: isDark ? 0.42 : 0.22),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: iconColor.withValues(alpha: isDark ? 0.22 : 0.16),
                    blurRadius: 10,
                    spreadRadius: 0.2,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: 18,
                color: iconColor,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.headline(brightness).copyWith(
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
            if (trailingBadge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.neutralFill(brightness),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  trailingBadge!,
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary(brightness),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(right: 2),
                child: CupertinoActivityIndicator(radius: 9),
              )
            else
              Icon(
                CupertinoIcons.chevron_right,
                size: 16,
                color: AppColors.textTertiary(brightness),
              ),
          ],
        ),
      ),
    );
  }
}

class _CreatorDetailsCard extends StatelessWidget {
  const _CreatorDetailsCard({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    return GlassContainer(
      borderRadius: BorderRadius.circular(24),
      blurSigma: 24,
      padding: const EdgeInsets.all(18),
      backgroundColor:
          isDark ? const Color(0xE00A1924) : const Color(0xF5F4FAF8),
      borderColor: emerald.withValues(alpha: isDark ? 0.42 : 0.28),
      shadows: [
        BoxShadow(
          color: (isDark ? emerald : Colors.black)
              .withValues(alpha: isDark ? 0.16 : 0.05),
          blurRadius: 18,
          offset: const Offset(0, 6),
          spreadRadius: -4,
        ),
      ],
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          emerald.withValues(alpha: 0.20),
                          const Color(0xFF0A2540).withValues(alpha: 0.36),
                        ]
                      : [
                          emerald.withValues(alpha: 0.10),
                          const Color(0xFF0A2540).withValues(alpha: 0.05),
                        ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              // Circular real photo avatar with crisp accent ring + KM fallback
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [emerald, accent],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: emerald.withValues(alpha: isDark ? 0.42 : 0.28),
                      blurRadius: 14,
                      spreadRadius: 0.5,
                    ),
                    BoxShadow(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/creator_avatar.jpg',
                    width: 58,
                    height: 58,
                    fit: BoxFit.cover,
                    errorBuilder: (context, _, _) => Container(
                      width: 58,
                      height: 58,
                      color: isDark
                          ? const Color(0xFF10241D)
                          : const Color(0xFFF0FAF6),
                      alignment: Alignment.center,
                      child: Text(
                        'KM',
                        style: AppTextStyles.headline(brightness).copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: emerald,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ABOUT CREATOR',
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: emerald,
                        letterSpacing: 0.75,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Md. Khaled Masud',
                      style: AppTextStyles.title2(brightness).copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Assistant Director',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        color: AppColors.textSecondary(brightness),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: isDark ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: emerald.withValues(alpha: isDark ? 0.40 : 0.24),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.building_2_fill,
                            size: 11.5,
                            color: emerald,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Bangladesh Bank',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: emerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeedbackBoxCard extends StatelessWidget {
  const _FeedbackBoxCard({
    required this.brightness,
    required this.controller,
    required this.onSend,
    required this.onCopyEmail,
  });

  final Brightness brightness;
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onCopyEmail;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);

    return GlassContainer(
      borderRadius: BorderRadius.circular(22),
      blurSigma: 20,
      padding: const EdgeInsets.all(16),
      backgroundColor:
          isDark ? const Color(0xCC1C1C1E) : const Color(0xE6FFFFFF),
      borderColor: AppColors.border(brightness),
      shadows: isDark
          ? const []
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 5),
                spreadRadius: -4,
              ),
            ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.chat_bubble_text_fill, size: 16, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'SUGGESTION / COMPLAINT BOX',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Send suggestions, missing circular reports, or bug complaints directly.',
            style: AppTextStyles.caption(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
          const SizedBox(height: 10),
          CupertinoTextField(
            controller: controller,
            minLines: 3,
            maxLines: 5,
            placeholder: 'Write your suggestion or complaint...',
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border(brightness)),
            ),
            style: AppTextStyles.body(brightness).copyWith(fontSize: 14),
            placeholderStyle: AppTextStyles.body(brightness).copyWith(
              fontSize: 14,
              color: AppColors.textTertiary(brightness),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BouncingTap(
                  onTap: onSend,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          CupertinoIcons.paperplane_fill,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Send Feedback',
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
              ),
              const SizedBox(width: 8),
              BouncingTap(
                onTap: onCopyEmail,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neutralFill(brightness),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border(brightness)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.doc_on_clipboard,
                        size: 14,
                        color: AppColors.textPrimary(brightness),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Copy Email',
                        style: AppTextStyles.caption(brightness).copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            MailtoLauncher.feedbackEmail,
            style: AppTextStyles.caption(brightness).copyWith(
              color: AppColors.textTertiary(brightness),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
