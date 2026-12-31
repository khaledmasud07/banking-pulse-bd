import 'dart:ui' show lerpDouble;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/services/supabase_config.dart';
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
  final TextEditingController _contactController = TextEditingController();
  late final Future<PackageInfo?> _packageInfoFuture = _loadPackageInfo();
  bool _isPreparingApkShare = false;
  bool _isSubmittingFeedback = false;
  String _feedbackCategory = _feedbackCategories.first;

  static const List<String> _feedbackCategories = [
    'Suggestion',
    'Bug Report',
    'Missing Circular',
    'General',
  ];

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
    _contactController.dispose();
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
    if (_isSubmittingFeedback) return;
    AppHaptics.light();
    final msg = _feedbackController.text.trim();
    if (msg.length < 2) {
      showIosToast(
        context,
        message: 'Please enter a brief suggestion or complaint first',
        icon: CupertinoIcons.info_circle,
      );
      return;
    }

    final contact = _contactController.text.trim();
    setState(() => _isSubmittingFeedback = true);

    try {
      final client = SupabaseConfig.clientOrNull;
      if (client != null) {
        final info = await _packageInfoFuture;
        final appVer = info != null
            ? 'v${info.version} (${info.buildNumber})'
            : 'unknown';
        await client.from('user_feedback').insert({
          'category': _feedbackCategory,
          'message': msg,
          'contact_optional': contact.isNotEmpty ? contact : null,
          'app_version': appVer,
        });
        _feedbackController.clear();
        _contactController.clear();
        if (!mounted) return;
        AppHaptics.medium();
        showIosToast(
          context,
          message: 'Feedback delivered privately to creator!',
          icon: CupertinoIcons.checkmark_circle_fill,
        );
        return;
      }
    } catch (_) {
      // Fall back to direct email composer if network/Supabase fails.
    } finally {
      if (mounted) {
        setState(() => _isSubmittingFeedback = false);
      }
    }

    final composedBody = 'Category: $_feedbackCategory'
        '${contact.isNotEmpty ? '\nContact: $contact' : ''}\n\n$msg';
    final launched =
        await MailtoLauncher.launchFeedbackEmail(message: composedBody);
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
            'To: ${MailtoLauncher.feedbackEmail}\nSubject: ${MailtoLauncher.defaultSubject}\n\n$composedBody',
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
                    _BreathingHolidayMenuTile(
                      brightness: brightness,
                      iconColor: emerald,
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
                    categories: _feedbackCategories,
                    selectedCategory: _feedbackCategory,
                    onCategorySelected: (cat) {
                      AppHaptics.selection();
                      setState(() => _feedbackCategory = cat);
                    },
                    controller: _feedbackController,
                    contactController: _contactController,
                    isSubmitting: _isSubmittingFeedback,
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
                    iconColor.withValues(alpha: isDark ? 0.19 : 0.12),
                    iconColor.withValues(alpha: isDark ? 0.09 : 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: iconColor.withValues(alpha: isDark ? 0.28 : 0.16),
                  width: 0.75,
                ),
                boxShadow: [
                  BoxShadow(
                    color: iconColor.withValues(alpha: isDark ? 0.11 : 0.08),
                    blurRadius: 7,
                    spreadRadius: 0,
                    offset: const Offset(0, 1.5),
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

class _BreathingHolidayMenuTile extends StatefulWidget {
  const _BreathingHolidayMenuTile({
    required this.brightness,
    required this.iconColor,
    required this.onTap,
  });

  final Brightness brightness;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  State<_BreathingHolidayMenuTile> createState() =>
      _BreathingHolidayMenuTileState();
}

class _BreathingHolidayMenuTileState extends State<_BreathingHolidayMenuTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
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
    final brightness = widget.brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = widget.iconColor;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = _pulse.value;
        final glowOpacity = lerpDouble(0.06, 0.24, t)!;
        final blur = lerpDouble(10.0, 14.0, t)!;
        final borderAlpha = lerpDouble(0.14, 0.34, t)!;

        return BouncingTap(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
            decoration: BoxDecoration(
              color: emerald.withValues(
                alpha: lerpDouble(0.02, isDark ? 0.10 : 0.06, t)!,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: emerald.withValues(alpha: borderAlpha),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: emerald.withValues(alpha: glowOpacity),
                  blurRadius: blur,
                  spreadRadius: 0.5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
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
                        emerald.withValues(
                          alpha: lerpDouble(
                            isDark ? 0.20 : 0.12,
                            isDark ? 0.34 : 0.22,
                            t,
                          )!,
                        ),
                        emerald.withValues(alpha: isDark ? 0.10 : 0.06),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: emerald.withValues(alpha: borderAlpha + 0.06),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: emerald.withValues(alpha: glowOpacity),
                        blurRadius: blur,
                        spreadRadius: 0.5,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                  child: Icon(
                    CupertinoIcons.calendar,
                    size: 18,
                    color: emerald,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bank Holiday Calendar',
                        style: AppTextStyles.headline(brightness).copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Official Bangladesh Bank holidays',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(brightness).copyWith(
                          color: AppColors.textSecondary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: lerpDouble(0.45, 1.0, t)!),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: emerald.withValues(
                          alpha: lerpDouble(0.18, 0.55, t)!,
                        ),
                        blurRadius: 6,
                        spreadRadius: 0.5,
                      ),
                    ],
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 16,
                  color: AppColors.textTertiary(brightness),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CreatorDetailsCard extends StatefulWidget {
  const _CreatorDetailsCard({required this.brightness});

  final Brightness brightness;

  @override
  State<_CreatorDetailsCard> createState() => _CreatorDetailsCardState();
}

class _CreatorDetailsCardState extends State<_CreatorDetailsCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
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
    final brightness = widget.brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final emeraldGold = Color.lerp(emerald, const Color(0xFFD4AF37), 0.35)!;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = _pulse.value;
        final cardGlowAlpha = lerpDouble(0.08, 0.16, t)!;
        final borderAlpha = lerpDouble(
          isDark ? 0.30 : 0.26,
          isDark ? 0.46 : 0.40,
          t,
        )!;
        final haloAlpha = lerpDouble(0.08, 0.16, t)!;

        return GlassContainer(
          borderRadius: BorderRadius.circular(24),
          blurSigma: 22,
          padding: const EdgeInsets.all(20),
          backgroundColor:
              isDark ? const Color(0xEB181C22) : const Color(0xFAFCFCFD),
          borderColor: emeraldGold.withValues(alpha: borderAlpha),
          shadows: [
            BoxShadow(
              color: emeraldGold.withValues(alpha: cardGlowAlpha),
              blurRadius: 16,
              spreadRadius: 0.4,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
              blurRadius: 14,
              offset: const Offset(0, 5),
              spreadRadius: -3,
            ),
          ],
          child: Row(
            children: [
              // 64px circle framed by a thin crisp white inner ring + subtle emerald outer ring + delicate halo
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      emerald.withValues(alpha: 0.85),
                      emeraldGold.withValues(alpha: 0.65),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: emeraldGold.withValues(alpha: haloAlpha),
                      blurRadius: 12,
                      spreadRadius: 0.6,
                    ),
                  ],
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? const Color(0xFF181C22) : Colors.white,
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/creator_avatar.jpg',
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (context, _, _) => Container(
                        width: 64,
                        height: 64,
                        color: isDark
                            ? const Color(0xFF10241D)
                            : const Color(0xFFF0FAF6),
                        alignment: Alignment.center,
                        child: Text(
                          'KM',
                          style: AppTextStyles.headline(brightness).copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: emerald,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CREATOR & DEVELOPER',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: isDark
                            ? emerald.withValues(alpha: 0.90)
                            : const Color(0xFF3F6B5D),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Md. Khaled Masud',
                      style: AppTextStyles.title2(brightness).copyWith(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.35,
                        color: isDark
                            ? const Color(0xFFF9FAFB)
                            : const Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Assistant Director',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: isDark ? 0.16 : 0.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: emerald.withValues(alpha: isDark ? 0.30 : 0.18),
                          width: 0.7,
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
                              fontWeight: FontWeight.w600,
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
        );
      },
    );
  }
}

class _FeedbackBoxCard extends StatelessWidget {
  const _FeedbackBoxCard({
    required this.brightness,
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
    required this.controller,
    required this.contactController,
    required this.isSubmitting,
    required this.onSend,
    required this.onCopyEmail,
  });

  final Brightness brightness;
  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final TextEditingController controller;
  final TextEditingController contactController;
  final bool isSubmitting;
  final VoidCallback onSend;
  final VoidCallback onCopyEmail;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: emerald.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.lock_fill, size: 10, color: emerald),
                    const SizedBox(width: 4),
                    Text(
                      'Private',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Submitted feedback goes privately to the developer inbox—never visible inside the app.',
            style: AppTextStyles.caption(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
          const SizedBox(height: 12),

          // Category Chips
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final cat in categories)
                BouncingTap(
                  onTap: () => onCategorySelected(cat),
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selectedCategory == cat
                          ? accent.withValues(alpha: isDark ? 0.24 : 0.12)
                          : AppColors.neutralFill(brightness),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selectedCategory == cat
                            ? accent.withValues(alpha: 0.45)
                            : AppColors.border(brightness),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      cat,
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 11.5,
                        fontWeight: selectedCategory == cat
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selectedCategory == cat
                            ? accent
                            : AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),
          CupertinoTextField(
            controller: controller,
            minLines: 3,
            maxLines: 5,
            placeholder: 'Write your suggestion, missing circular or issue...',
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
          const SizedBox(height: 9),
          CupertinoTextField(
            controller: contactController,
            maxLines: 1,
            placeholder: 'Email or phone (optional, for reply)',
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border(brightness)),
            ),
            style: AppTextStyles.body(brightness).copyWith(fontSize: 13.5),
            placeholderStyle: AppTextStyles.body(brightness).copyWith(
              fontSize: 13.5,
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isSubmitting)
                          const CupertinoActivityIndicator(
                            radius: 8,
                            color: Colors.white,
                          )
                        else
                          const Icon(
                            CupertinoIcons.paperplane_fill,
                            size: 15,
                            color: Colors.white,
                          ),
                        const SizedBox(width: 7),
                        Text(
                          isSubmitting ? 'Submitting...' : 'Submit Feedback',
                          style: const TextStyle(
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
