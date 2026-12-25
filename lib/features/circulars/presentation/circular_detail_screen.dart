import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../ai_summary/presentation/ai_summary_sheet.dart';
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

/// Full Circular Detail View with metadata, in-app PDF viewer & AI summary,
/// active Bookmark/Share controls, and Policy History & Amendments timeline.
class CircularDetailScreen extends ConsumerWidget {
  const CircularDetailScreen({
    super.key,
    required this.circular,
    this.heroTag,
  });

  final CircularModel circular;
  final String? heroTag;

  Future<void> _shareCircular(BuildContext context) async {
    AppHaptics.light();
    final payload = '${circular.circularNumber} (${circular.department.code})\n'
        '${circular.title}\n'
        'Issued: ${circular.formattedIssueDate} · Effective: ${circular.formattedEffectiveDate}';
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Circular reference copied to share',
      icon: CupertinoIcons.share,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          circular.circularNumber,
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, size: 22, color: accent),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () {
                AppHaptics.light();
                final added = ref
                    .read(bookmarksProvider.notifier)
                    .toggleCircular(circular.id);
                showIosToast(
                  context,
                  message: added
                      ? 'Saved to Bookmarks'
                      : 'Removed from Bookmarks',
                  icon: added
                      ? CupertinoIcons.bookmark_fill
                      : CupertinoIcons.bookmark,
                );
              },
              child: Icon(
                isSaved
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                size: 20,
                color: isSaved ? accent : AppColors.textPrimary(brightness),
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.only(left: 4),
              onPressed: () => _shareCircular(context),
              child: Icon(
                CupertinoIcons.share,
                size: 20,
                color: AppColors.textPrimary(brightness),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding + 28),
        children: [
          // Header Card: Department tag + Status + Full Title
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
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            deptColor.withValues(alpha: isDark ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(7),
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
                        horizontal: 9,
                        vertical: 4,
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
                        borderRadius: BorderRadius.circular(7),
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
                  ],
                ),
                const SizedBox(height: 12),
                if (heroTag != null)
                  Hero(
                    tag: heroTag!,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        circular.title,
                        style: AppTextStyles.title2(brightness).copyWith(
                          height: 1.25,
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    circular.title,
                    style: AppTextStyles.title2(brightness).copyWith(
                      height: 1.25,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  circular.department.fullName,
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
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

          // Primary Action Bar (Built-in PDF Viewer + AI Summary + Annotate)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: BouncingTap(
                  onTap: () => pushPdfViewer(context, circular),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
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
                              fontSize: 13,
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
                flex: 3,
                child: BouncingTap(
                  onTap: () => showAiSummarySheet(context, circular: circular),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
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
                              fontSize: 13,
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
                label: 'Annotate PDF in built-in viewer',
                child: BouncingTap(
                  onTap: () => pushPdfViewer(context, circular),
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
                      CupertinoIcons.pencil_outline,
                      size: 19,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Save Offline status pill bar
          _OfflineStatusBar(circular: circular),

          const SizedBox(height: 14),

          // Metadata Grid
          Container(
            padding: const EdgeInsets.all(16),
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
                _metaDivider(brightness),
                _MetadataRow(
                  label: 'Effective Date',
                  value: circular.formattedEffectiveDate,
                ),
                _metaDivider(brightness),
                _MetadataRow(
                  label: 'Compliance Deadline',
                  value: circular.formattedDeadline ?? 'No fixed deadline',
                  valueColor: circular.hasDeadline
                      ? AppColors.negative(brightness)
                      : AppColors.textSecondary(brightness),
                ),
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

          // Executive Summary & Key Directives
          Container(
            padding: const EdgeInsets.all(16),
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
                Text(
                  'SUMMARY & KEY DIRECTIVES',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: accent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  circular.summary,
                  style: AppTextStyles.body(brightness).copyWith(height: 1.48),
                ),
                const SizedBox(height: 12),
                for (final point in circular.keyHighlights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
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

class _OfflineStatusBar extends ConsumerWidget {
  const _OfflineStatusBar({required this.circular});

  final CircularModel circular;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final cacheState = ref.watch(offlineCacheProvider);
    final entry = cacheState.entryFor(circular.id);
    final isDownloading = cacheState.isDownloading(circular.id);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(brightness), width: 1),
      ),
      child: Row(
        children: [
          Icon(
            entry != null
                ? CupertinoIcons.checkmark_seal_fill
                : CupertinoIcons.cloud_download,
            size: 18,
            color: entry != null ? emerald : accent,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry != null ? 'Offline Ready' : 'Save PDF for Offline',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
                Text(
                  entry != null
                      ? 'Cached locally · ${entry.formattedSize}'
                      : 'Access this circular without internet',
                  style: AppTextStyles.caption(brightness),
                ),
              ],
            ),
          ),
          if (isDownloading)
            const CupertinoActivityIndicator()
          else if (entry != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              onPressed: () async {
                AppHaptics.selection();
                await ref
                    .read(offlineCacheProvider.notifier)
                    .removeCached(circular.id);
                if (!context.mounted) return;
                showIosToast(
                  context,
                  message: 'Removed offline copy',
                  icon: CupertinoIcons.trash,
                );
              },
              child: Text(
                'Remove',
                style: AppTextStyles.caption(brightness).copyWith(
                  color: AppColors.negative(brightness),
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            CupertinoButton(
              color: accent.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              borderRadius: BorderRadius.circular(999),
              onPressed: () async {
                AppHaptics.light();
                final saved = await ref
                    .read(offlineCacheProvider.notifier)
                    .cacheCircular(circular);
                if (!context.mounted) return;
                if (saved != null) {
                  showIosToast(
                    context,
                    message: 'Saved offline (${saved.formattedSize})',
                    icon: CupertinoIcons.checkmark_circle_fill,
                  );
                }
              },
              child: Text(
                'Save Offline',
                style: AppTextStyles.caption(brightness).copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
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
