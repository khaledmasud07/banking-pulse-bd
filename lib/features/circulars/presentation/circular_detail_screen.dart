import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/services/gemini_summary_service.dart';
import '../../../core/services/supabase_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../ai_summary/models/ai_summary_model.dart';
import '../../ai_summary/presentation/ai_summary_sheet.dart';
import '../../ai_summary/providers/ai_summary_provider.dart';
import '../../pdf_viewer/presentation/pdf_viewer_screen.dart';
import '../../saved/providers/offline_cache_provider.dart';
import '../data/mock_circulars_data.dart';
import '../models/circular_model.dart';
import '../providers/circulars_provider.dart';
import 'widgets/policy_timeline.dart';

/// Opens a circular detail view using a native Cupertino page transition.
Future<void> pushCircularDetail(
  BuildContext context,
  CircularModel circular, {
  String? heroTag,
}) {
  AppHaptics.light();
  return Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => CircularDetailScreen(
        circular: circular,
        heroTag: heroTag,
      ),
    ),
  );
}

/// Polished Apple-style Circular Detail View with silent background PDF caching,
/// balanced action bar (`Open PDF` + `AI Summary` + Bookmark/Share), compact
/// metadata table, and Summary & Key Directives.
class CircularDetailScreen extends ConsumerStatefulWidget {
  const CircularDetailScreen({
    super.key,
    required this.circular,
    this.heroTag,
  });

  final CircularModel circular;
  final String? heroTag;

  @override
  ConsumerState<CircularDetailScreen> createState() =>
      _CircularDetailScreenState();
}

class _CircularDetailScreenState extends ConsumerState<CircularDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Silently warm offline PDF cache and cached Bangla summary in background.
    Future.microtask(() {
      if (!mounted || !SupabaseConfig.isConfigured) return;
      ref.read(aiSummaryCacheProvider.notifier).load(
            circular: widget.circular,
            language: AiSummaryLanguage.bangla,
          );
      final url = widget.circular.pdfUrl;
      if (url == null || !url.contains('bb.org.bd')) return;
      final cache = ref.read(offlineCacheProvider);
      if (!cache.isCached(widget.circular.id) &&
          !cache.isDownloading(widget.circular.id)) {
        ref.read(offlineCacheProvider.notifier).cacheCircular(widget.circular);
      }
    });
  }

  Future<void> _shareCircular(BuildContext context) async {
    AppHaptics.light();
    final c = widget.circular;
    final payload = '${c.circularNumber} (${c.department.code})\n'
        '${c.title}\n'
        'Issued: ${c.formattedIssueDate}';
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Circular reference copied to share',
      icon: CupertinoIcons.share,
    );
  }

  void _toggleBookmark(BuildContext context) {
    AppHaptics.light();
    final added =
        ref.read(bookmarksProvider.notifier).toggleCircular(widget.circular.id);
    showIosToast(
      context,
      message: added ? 'Saved to Bookmarks' : 'Removed from Bookmarks',
      icon: added ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
    );
  }

  @override
  Widget build(BuildContext context) {
    final circular = widget.circular;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final isSaved = ref.watch(
      bookmarksProvider.select((s) => s.isCircularSaved(circular.id)),
    );
    final verifiedPages = ref.watch(
          offlineCacheProvider
              .select((s) => s.verifiedPageCountFor(circular.id)),
        ) ??
        circular.pageCount;
    final allCirculars = ref.watch(circularsDataProvider);
    final replacingNode = circular.replacingCircular;
    CircularModel? replacingTarget;
    if (replacingNode != null) {
      for (final c in allCirculars) {
        if (c.id == replacingNode.circularId) {
          replacingTarget = c;
          break;
        }
      }
      replacingTarget ??= MockCircularsData.findById(replacingNode.circularId);
    }
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final hasDistinctEffectiveDate =
        circular.effectiveDate.year != circular.issueDate.year ||
            circular.effectiveDate.month != circular.issueDate.month ||
            circular.effectiveDate.day != circular.issueDate.day;

    final banglaSummary = ref.watch(
          aiSummaryCacheProvider
              .select((m) => m['${circular.id}_bn']?.value),
        ) ??
        GeminiSummaryService.buildQuickBanglaSummary(circular);
    final summaryText = banglaSummary.executiveSummary.isNotEmpty
        ? banglaSummary.executiveSummary
        : GeminiSummaryService.buildQuickBanglaSummary(circular)
            .executiveSummary;
    final banglaPoints = banglaSummary.keyTakeaways.take(3).toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          circular.department.code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.headline(brightness).copyWith(fontSize: 15),
        ),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            AppHaptics.light();
            Navigator.of(context).pop();
          },
          child: Icon(CupertinoIcons.back, size: 22, color: accent),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => pushPdfViewer(context, circular),
          child: Icon(
            CupertinoIcons.pencil_outline,
            size: 20,
            color: accent,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding + 32),
        children: [
          // Refined Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.border(brightness),
                width: 1,
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                        spreadRadius: -4,
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            deptColor.withValues(alpha: isDark ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        circular.department.code,
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          color: deptColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: circular.status == CircularStatus.superseded
                            ? AppColors.negativeFill(brightness)
                            : (circular.status == CircularStatus.amended
                                ? (isDark
                                        ? AppColors.systemOrangeDark
                                        : AppColors.systemOrangeLight)
                                    .withValues(alpha: isDark ? 0.22 : 0.14)
                                : AppColors.neutralFill(brightness)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        circular.status == CircularStatus.superseded
                            ? 'SUPERSEDED · OBSOLETE'
                            : circular.status.label.toUpperCase(),
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          color: circular.status == CircularStatus.superseded
                              ? AppColors.negative(brightness)
                              : (circular.status == CircularStatus.amended
                                  ? (isDark
                                      ? AppColors.systemOrangeDark
                                      : const Color(0xFFB45309))
                                  : AppColors.textSecondary(brightness)),
                        ),
                      ),
                    ),
                    if (circular.isMaster)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: emerald.withValues(alpha: isDark ? 0.24 : 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'MASTER',
                          style: AppTextStyles.categoryTag(brightness).copyWith(
                            color: emerald,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (widget.heroTag != null)
                  Hero(
                    tag: widget.heroTag!,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        circular.title,
                        style: AppTextStyles.title2(brightness).copyWith(
                          height: 1.24,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    circular.title,
                    style: AppTextStyles.title2(brightness).copyWith(
                      height: 1.24,
                      letterSpacing: -0.3,
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  '${circular.circularNumber} · ${circular.formattedIssueDate}',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  circular.department.fullName,
                  style: AppTextStyles.caption(brightness).copyWith(
                    color: AppColors.textTertiary(brightness),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          if (replacingNode != null && replacingTarget != null) ...[
            _ReplacingCircularBanner(
              isSuperseded: circular.status == CircularStatus.superseded,
              replacingNode: replacingNode,
              onTap: () => pushCircularDetail(context, replacingTarget!),
            ),
            const SizedBox(height: 14),
          ],

          // Balanced Primary Action Bar (Open PDF + AI Summary + Bookmark & Share)
          Row(
            children: [
              Expanded(
                flex: 4,
                child: BouncingTap(
                  onTap: () => pushPdfViewer(context, circular),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          CupertinoIcons.doc_richtext,
                          size: 17,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Open PDF',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.subheadline(brightness)
                                .copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: BouncingTap(
                  onTap: () => showAiSummarySheet(context, circular: circular),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: emerald.withValues(alpha: isDark ? 0.45 : 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          CupertinoIcons.sparkles,
                          size: 16,
                          color: emerald,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'AI Summary',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.subheadline(brightness)
                                .copyWith(
                              color: emerald,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: isSaved ? 'Remove bookmark' : 'Bookmark circular',
                child: BouncingTap(
                  onTap: () => _toggleBookmark(context),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isSaved
                          ? accent.withValues(alpha: isDark ? 0.24 : 0.12)
                          : AppColors.card(brightness),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSaved
                            ? accent.withValues(alpha: 0.45)
                            : AppColors.border(brightness),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      isSaved
                          ? CupertinoIcons.bookmark_fill
                          : CupertinoIcons.bookmark,
                      size: 18,
                      color:
                          isSaved ? accent : AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Share circular reference',
                child: BouncingTap(
                  onTap: () => _shareCircular(context),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.card(brightness),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.border(brightness),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      CupertinoIcons.share,
                      size: 18,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Compact Grouped iOS Metadata Table (hides empty/redundant rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppColors.border(brightness),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                _MetadataRow(
                  label: 'Circular No.',
                  value: circular.circularNumber,
                ),
                _metaDivider(brightness),
                _MetadataRow(
                  label: 'Department',
                  value: circular.department.code,
                ),
                _metaDivider(brightness),
                _MetadataRow(
                  label: 'Issue Date',
                  value: circular.formattedIssueDate,
                ),
                if (hasDistinctEffectiveDate) ...[
                  _metaDivider(brightness),
                  _MetadataRow(
                    label: 'Effective Date',
                    value: circular.formattedEffectiveDate,
                  ),
                ],
                if (circular.hasDeadline) ...[
                  _metaDivider(brightness),
                  _MetadataRow(
                    label: 'Compliance Deadline',
                    value: circular.formattedDeadline!,
                    valueColor: AppColors.negative(brightness),
                  ),
                ],
                if (verifiedPages != null && verifiedPages > 0) ...[
                  _metaDivider(brightness),
                  _MetadataRow(
                    label: 'Document Length',
                    value:
                        '$verifiedPages ${verifiedPages == 1 ? 'page' : 'pages'} (PDF)',
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Polished Bangla-First Summary & Key Directives Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.card(brightness),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppColors.border(brightness),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'সারসংক্ষেপ ও মূল নির্দেশনা',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                        color: emerald,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'বাংলা',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textTertiary(brightness),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  summaryText,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 14.5,
                    height: 1.62,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
                if (banglaPoints.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final point in banglaPoints)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: deptColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              point,
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 13.5,
                                color: AppColors.textPrimary(brightness),
                                height: 1.54,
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

          // Amendment & Version Tracker Timeline
          if (circular.amendments.isNotEmpty) ...[
            const SizedBox(height: 14),
            PolicyTimeline(
              currentCircularId: circular.id,
              nodes: circular.amendments,
              onOpenCircular: (target) => pushCircularDetail(context, target),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaDivider(Brightness brightness) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Divider(height: 1, color: AppColors.border(brightness)),
      );
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.subheadline(brightness).copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.subheadline(brightness).copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary(brightness),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReplacingCircularBanner extends StatelessWidget {
  const _ReplacingCircularBanner({
    required this.isSuperseded,
    required this.replacingNode,
    required this.onTap,
  });

  final bool isSuperseded;
  final AmendmentNode replacingNode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bannerColor = isSuperseded
        ? AppColors.negative(brightness)
        : (isDark ? AppColors.systemOrangeDark : const Color(0xFFB45309));
    final bgColor = isSuperseded
        ? AppColors.negativeFill(brightness)
        : (isDark ? AppColors.systemOrangeDark : AppColors.systemOrangeLight)
            .withValues(alpha: isDark ? 0.18 : 0.12);

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: bannerColor.withValues(alpha: isDark ? 0.45 : 0.3),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSuperseded
                  ? CupertinoIcons.exclamationmark_triangle_fill
                  : CupertinoIcons.arrow_branch,
              size: 20,
              color: bannerColor,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isSuperseded
                        ? 'OBSOLETE / SUPERSEDED CIRCULAR'
                        : 'UPDATED / AMENDED BY NEWER CIRCULAR',
                    style: AppTextStyles.categoryTag(brightness).copyWith(
                      color: bannerColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Replaced by ${replacingNode.circularNumber}',
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap to open the current active circular',
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: bannerColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: bannerColor,
            ),
          ],
        ),
      ),
    );
  }
}
