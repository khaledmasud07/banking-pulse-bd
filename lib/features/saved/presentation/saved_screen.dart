import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/mailto_launcher.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../../../core/widgets/ios_toast.dart';
import 'widgets/bookmarks_view.dart';
import 'widgets/deadlines_calendar_view.dart';

enum _SavedSegment { bookmarks, deadlines }

/// Phase 4 Saved Tab combining offline-cached Bookmarks, an automatic
/// Apple Calendar-styled compliance Deadline Tracker, and Creator/Feedback cards.
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen>
    with AutomaticKeepAliveClientMixin {
  _SavedSegment _segment = _SavedSegment.bookmarks;
  final TextEditingController _feedbackController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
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
                eyebrow: 'PERSONAL LIBRARY',
                title: 'Saved',
              ),
            ),
          ),

          // Segmented Control: Bookmarks | Deadlines
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<_SavedSegment>(
                  groupValue: _segment,
                  thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                  backgroundColor: AppColors.neutralFill(brightness),
                  onValueChanged: (value) {
                    if (value == null) return;
                    AppHaptics.light();
                    setState(() => _segment = value);
                  },
                  children: {
                    _SavedSegment.bookmarks: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Bookmarks',
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ),
                    _SavedSegment.deadlines: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Deadlines',
                        style: AppTextStyles.subheadline(brightness).copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                    ),
                  },
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.025),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _segment == _SavedSegment.bookmarks
                    ? const BookmarksView(key: ValueKey('bookmarks'))
                    : const DeadlinesCalendarView(key: ValueKey('deadlines')),
              ),
            ),
          ),

          // Creator Details & Suggestion / Complaint Box
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, bottomSpace),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(height: 1, color: AppColors.border(brightness)),
                  const SizedBox(height: 18),
                  _CreatorDetailsCard(brightness: brightness),
                  const SizedBox(height: 12),
                  _FeedbackBoxCard(
                    brightness: brightness,
                    controller: _feedbackController,
                    onSend: _sendFeedback,
                    onCopyEmail: _copyEmail,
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

class _CreatorDetailsCard extends StatelessWidget {
  const _CreatorDetailsCard({required this.brightness});

  final Brightness brightness;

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
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  emerald.withValues(alpha: isDark ? 0.34 : 0.18),
                  accent.withValues(alpha: isDark ? 0.28 : 0.14),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: emerald.withValues(alpha: isDark ? 0.35 : 0.22),
              ),
            ),
            child: Icon(
              CupertinoIcons.person_crop_circle_fill,
              size: 26,
              color: emerald,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ABOUT CREATOR',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: emerald,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Md. Khaled Masud',
                  style: AppTextStyles.headline(brightness).copyWith(
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Assistant Director · Bangladesh Bank',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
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
