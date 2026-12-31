import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/gemini_summary_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../circulars/models/circular_model.dart';
import '../models/ai_summary_model.dart';
import '../providers/ai_summary_provider.dart';

/// Opens the frosted-glass Gemini AI Summary `DraggableScrollableSheet` for [circular].
Future<void> showAiSummarySheet(
  BuildContext context, {
  required CircularModel circular,
}) {
  AppHaptics.light();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 360),
      reverseDuration: Duration(milliseconds: 240),
      curve: Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (_) => _AiSummaryDraggableSheet(circular: circular),
  );
}

class _AiSummaryDraggableSheet extends ConsumerStatefulWidget {
  const _AiSummaryDraggableSheet({required this.circular});

  final CircularModel circular;

  @override
  ConsumerState<_AiSummaryDraggableSheet> createState() =>
      _AiSummaryDraggableSheetState();
}

class _AiSummaryDraggableSheetState
    extends ConsumerState<_AiSummaryDraggableSheet> {
  AiSummaryLanguage _language = AiSummaryLanguage.bangla;
  ScrollController? _sheetScrollController;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _ensureLoaded(_language));
  }

  void _ensureLoaded(AiSummaryLanguage lang, {bool forceRefresh = false}) {
    if (!mounted) return;
    ref.read(aiSummaryCacheProvider.notifier).load(
          circular: widget.circular,
          language: lang,
          forceRefresh: forceRefresh,
        );
  }

  Future<void> _copySummary(AiSummaryModel summary) async {
    AppHaptics.light();
    await Clipboard.setData(
      ClipboardData(text: summary.toShareText(widget.circular.circularNumber)),
    );
    if (!mounted) return;
    showIosToast(
      context,
      message: 'AI summary copied',
      icon: CupertinoIcons.doc_on_doc_fill,
    );
  }

  Future<void> _shareSummary(AiSummaryModel summary) async {
    AppHaptics.light();
    await Clipboard.setData(
      ClipboardData(text: summary.toShareText(widget.circular.circularNumber)),
    );
    if (!mounted) return;
    showIosToast(
      context,
      message: 'Formatted summary ready to share',
      icon: CupertinoIcons.share,
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    final stateMap = ref.watch(aiSummaryCacheProvider);
    final entry = stateMap['${widget.circular.id}_${_language.code}'] ??
        const AsyncLoading<AiSummaryModel>();
    final summaryData = entry.value;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      snap: true,
      snapSizes: const [0.65, 0.94],
      builder: (context, scrollController) {
        _sheetScrollController = scrollController;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xE81C1C1E)
                    : const Color(0xEDFFFFFF),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(color: AppColors.border(brightness), width: 1),
                ),
              ),
              child: Column(
                children: [
                  // Prominent Draggable Grabber + Header inside a scrollable sliver
                  // so dragging the top handle expands smoothly up to 94%.
                  Expanded(
                    child: CustomScrollView(
                      controller: scrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              Center(
                                child: Container(
                                  width: 48,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    color: AppColors.textTertiary(brightness)
                                        .withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  12,
                                  14,
                                  10,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: emerald.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        CupertinoIcons.sparkles,
                                        size: 18,
                                        color: emerald,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'AI Summary',
                                            style:
                                                AppTextStyles.title2(brightness),
                                          ),
                                          Text(
                                            widget.circular.circularNumber,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.caption(
                                              brightness,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Regenerate',
                                      onPressed: () {
                                        AppHaptics.light();
                                        _ensureLoaded(
                                          _language,
                                          forceRefresh: true,
                                        );
                                      },
                                      icon: Icon(
                                        CupertinoIcons.refresh,
                                        size: 18,
                                        color:
                                            AppColors.textSecondary(brightness),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        AppHaptics.light();
                                        Navigator.of(context).pop();
                                      },
                                      style: IconButton.styleFrom(
                                        backgroundColor:
                                            AppColors.neutralFill(brightness),
                                        minimumSize: const Size(32, 32),
                                        padding: const EdgeInsets.all(6),
                                      ),
                                      icon: Icon(
                                        CupertinoIcons.xmark,
                                        size: 15,
                                        color:
                                            AppColors.textSecondary(brightness),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: CupertinoSlidingSegmentedControl<
                                      AiSummaryLanguage>(
                                    groupValue: _language,
                                    thumbColor: isDark
                                        ? const Color(0xFF3A3A3C)
                                        : Colors.white,
                                    backgroundColor:
                                        AppColors.neutralFill(brightness),
                                    onValueChanged: (lang) {
                                      if (lang == null) return;
                                      AppHaptics.light();
                                      setState(() => _language = lang);
                                      if (_sheetScrollController?.hasClients ==
                                          true) {
                                        _sheetScrollController!.jumpTo(0);
                                      }
                                      _ensureLoaded(lang);
                                    },
                                    children: {
                                      for (final lang
                                          in AiSummaryLanguage.values)
                                        lang: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            lang.label,
                                            style: AppTextStyles.subheadline(
                                                    brightness)
                                                .copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary(
                                                brightness,
                                              ),
                                            ),
                                          ),
                                        ),
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: entry.isLoading || summaryData == null
                              ? _ShimmerSkeleton(controller: null)
                              : _SummaryContent(
                                  controller: null,
                                  summary: summaryData,
                                  emerald: emerald,
                                  accent: accent,
                                ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom Copy & Share action bar
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: AppColors.border(brightness),
                            width: 0.7,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: CupertinoButton(
                              color: AppColors.neutralFill(brightness),
                              borderRadius: BorderRadius.circular(14),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              onPressed: summaryData == null
                                  ? null
                                  : () => _copySummary(summaryData),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    CupertinoIcons.doc_on_doc,
                                    size: 16,
                                    color: AppColors.textPrimary(brightness),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _language == AiSummaryLanguage.bangla
                                        ? 'কপি করুন'
                                        : 'Copy',
                                    style: AppTextStyles.subheadline(brightness)
                                        .copyWith(
                                      color: AppColors.textPrimary(brightness),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CupertinoButton(
                              color: accent,
                              borderRadius: BorderRadius.circular(14),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              onPressed: summaryData == null
                                  ? null
                                  : () => _shareSummary(summaryData),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    CupertinoIcons.share,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _language == AiSummaryLanguage.bangla
                                        ? 'শেয়ার'
                                        : 'Share',
                                    style: AppTextStyles.subheadline(brightness)
                                        .copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryContent extends StatelessWidget {
  const _SummaryContent({
    this.controller,
    required this.summary,
    required this.emerald,
    required this.accent,
  });

  final ScrollController? controller;
  final AiSummaryModel summary;
  final Color emerald;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final isBn = summary.language == AiSummaryLanguage.bangla;

    return ListView(
      controller: controller,
      shrinkWrap: controller == null,
      physics: controller == null
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      children: [
        // Source badge
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: emerald.withValues(alpha: isDark ? 0.20 : 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                summary.isLiveGenerated
                    ? 'Gemini Live'
                    : (GeminiSummaryService.hasApiKey
                        ? 'Cached Preview'
                        : 'Offline Preview · Mock'),
                style: AppTextStyles.caption(brightness).copyWith(
                  color: emerald,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (summary.executiveSummary.isNotEmpty) ...[
          Text(
            isBn ? 'সারসংক্ষেপ' : 'EXECUTIVE SUMMARY',
            style: AppTextStyles.categoryTag(brightness).copyWith(color: emerald),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: emerald.withValues(alpha: isDark ? 0.14 : 0.07),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: emerald.withValues(alpha: isDark ? 0.34 : 0.22),
                width: 1,
              ),
            ),
            child: Text(
              summary.executiveSummary,
              style: AppTextStyles.body(brightness).copyWith(height: 1.5),
            ),
          ),
          const SizedBox(height: 18),
        ],

        // What Changed / Key Takeaways
        Text(
          isBn ? 'মূল বিষয়সমূহ' : 'KEY TAKEAWAYS',
          style: AppTextStyles.categoryTag(brightness).copyWith(color: accent),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppColors.secondaryCard(brightness),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border(brightness), width: 1),
          ),
          child: Column(
            children: [
              for (int i = 0; i < summary.keyTakeaways.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        summary.keyTakeaways[i],
                        style: AppTextStyles.body(brightness).copyWith(
                          height: 1.48,
                        ),
                      ),
                    ),
                  ],
                ),
                if (i < summary.keyTakeaways.length - 1)
                  const SizedBox(height: 10),
              ],
            ],
          ),
        ),

        if (summary.practicalImpact.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            isBn
                ? 'ব্যাংক ও শাখায় বাস্তব প্রভাব'
                : 'PRACTICAL IMPACT ON BANKS & BRANCHES',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border(brightness), width: 1),
            ),
            child: Column(
              children: [
                for (final entry in summary.practicalImpact.entries) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 78,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(
                              alpha: isDark ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            _impactLabel(entry.key, isBn),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            entry.value,
                            style: AppTextStyles.callout(brightness).copyWith(
                              color: AppColors.textPrimary(brightness),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 18),

        // Who It Affects
        Text(
          isBn ? 'প্রভাবিত পক্ষ' : 'WHO IT AFFECTS',
          style: AppTextStyles.categoryTag(brightness),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: summary.affectedParties.map((tag) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.38 : 0.20),
                  width: 1,
                ),
              ),
              child: Text(
                tag,
                style: AppTextStyles.subheadline(brightness).copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 18),

        // Mandatory Action Items & Deadlines
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: (summary.deadlineText != null
                    ? AppColors.negative(brightness)
                    : emerald)
                .withValues(alpha: isDark ? 0.15 : 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: (summary.deadlineText != null
                      ? AppColors.negative(brightness)
                      : emerald)
                  .withValues(alpha: isDark ? 0.36 : 0.22),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    summary.deadlineText != null
                        ? CupertinoIcons.clock_fill
                        : CupertinoIcons.checkmark_shield_fill,
                    size: 16,
                    color: summary.deadlineText != null
                        ? AppColors.negative(brightness)
                        : emerald,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isBn
                          ? 'বাধ্যতামূলক করণীয় ও সময়সীমা'
                          : 'MANDATORY ACTION ITEMS & DEADLINES',
                      style: AppTextStyles.categoryTag(brightness).copyWith(
                        color: summary.deadlineText != null
                            ? AppColors.negative(brightness)
                            : emerald,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final action in summary.effectiveActionItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• ',
                        style: AppTextStyles.callout(brightness).copyWith(
                          color: summary.deadlineText != null
                              ? AppColors.negative(brightness)
                              : emerald,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          action,
                          style: AppTextStyles.callout(brightness).copyWith(
                            color: AppColors.textPrimary(brightness),
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (summary.deadlineText != null) ...[
                const SizedBox(height: 6),
                Text(
                  isBn
                      ? 'শেষ সময়: ${summary.deadlineText}'
                      : 'Due: ${summary.deadlineText}',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: AppColors.negative(brightness),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),

        if (summary.referencedCirculars.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            isBn
                ? 'সংশ্লিষ্ট / পূর্ববর্তী সার্কুলার'
                : 'REFERENCED / SUPERSEDED CIRCULARS',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: summary.referencedCirculars.map((refNo) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                decoration: BoxDecoration(
                  color: AppColors.neutralFill(brightness),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  refNo,
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  String _impactLabel(String key, bool isBn) {
    return switch (key) {
      'credit' => isBn ? 'ক্রেডিট' : 'Credit',
      'treasury' => isBn ? 'ট্রেজারি' : 'Treasury',
      'forex_ad' => isBn ? 'ফরেক্স / এডি' : 'Forex / AD',
      'compliance' => isBn ? 'কমপ্লায়েন্স' : 'Compliance',
      _ => key.toUpperCase(),
    };
  }
}

/// Lightweight custom shimmer loader matching iOS sheet aesthetics.
class _ShimmerSkeleton extends StatefulWidget {
  const _ShimmerSkeleton({this.controller});

  final ScrollController? controller;

  @override
  State<_ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<_ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final base = AppColors.neutralFill(brightness);
    final highlight = brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.72);

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final slide = (_anim.value * 2) - 1;
        Widget bar({double width = double.infinity, double height = 16}) {
          return Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                begin: Alignment(slide - 1, 0),
                end: Alignment(slide + 1, 0),
                colors: [base, highlight, base],
              ),
            ),
          );
        }

        return ListView(
          controller: widget.controller,
          shrinkWrap: widget.controller == null,
          physics: widget.controller == null
              ? const NeverScrollableScrollPhysics()
              : const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            bar(width: 110, height: 12),
            const SizedBox(height: 12),
            bar(height: 18),
            const SizedBox(height: 8),
            bar(width: 240, height: 18),
            const SizedBox(height: 8),
            bar(height: 18),
            const SizedBox(height: 22),
            bar(width: 130, height: 12),
            const SizedBox(height: 12),
            Row(
              children: [
                bar(width: 96, height: 30),
                const SizedBox(width: 8),
                bar(width: 88, height: 30),
                const SizedBox(width: 8),
                bar(width: 100, height: 30),
              ],
            ),
            const SizedBox(height: 22),
            bar(height: 82),
          ],
        );
      },
    );
  }
}
