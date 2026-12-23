import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../../../core/widgets/ios_toast.dart';
import '../../models/pdf_annotation_models.dart';
import '../../providers/pdf_annotations_provider.dart';

enum _AnnotationTab { highlights, notes }

/// Opens the iOS-style Annotations & Notes bottom sheet for [circularId].
Future<void> showAnnotationsSheet(
  BuildContext context, {
  required String circularId,
  required ValueChanged<int> onJumpToPage,
}) {
  AppHaptics.light();
  return showIosModalSheet(
    context: context,
    builder: (_) => _AnnotationsSheetBody(
      circularId: circularId,
      onJumpToPage: onJumpToPage,
    ),
  );
}

class _AnnotationsSheetBody extends ConsumerStatefulWidget {
  const _AnnotationsSheetBody({
    required this.circularId,
    required this.onJumpToPage,
  });

  final String circularId;
  final ValueChanged<int> onJumpToPage;

  @override
  ConsumerState<_AnnotationsSheetBody> createState() =>
      _AnnotationsSheetBodyState();
}

class _AnnotationsSheetBodyState extends ConsumerState<_AnnotationsSheetBody> {
  _AnnotationTab _tab = _AnnotationTab.highlights;

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} · $hh:$mm';
  }

  Future<void> _attachNoteDialog(PdfHighlightModel highlight) async {
    final controller = TextEditingController(text: highlight.note ?? '');
    final saved = await showIosModalSheet<String>(
      context: context,
      builder: (sheetCtx) {
        final brightness = Theme.of(sheetCtx).brightness;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.paddingOf(sheetCtx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Attach Note to Highlight',
                style: AppTextStyles.title2(brightness),
              ),
              const SizedBox(height: 6),
              Text(
                '“${highlight.snippet}”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(brightness),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: controller,
                maxLines: 3,
                autofocus: true,
                placeholder: 'Add your compliance observation…',
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondaryCard(brightness),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border(brightness)),
                ),
                style: AppTextStyles.body(brightness),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  color: AppColors.accent(brightness),
                  borderRadius: BorderRadius.circular(14),
                  onPressed: () {
                    AppHaptics.light();
                    Navigator.of(sheetCtx).pop(controller.text);
                  },
                  child: const Text(
                    'Save Note',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();

    if (saved != null && saved.trim().isNotEmpty && mounted) {
      await ref.read(pdfAnnotationsProvider.notifier).attachNoteToHighlight(
            circularId: widget.circularId,
            highlightId: highlight.id,
            content: saved,
          );
      if (mounted) {
        showIosToast(context, message: 'Note attached to highlight');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final stateMap = ref.watch(pdfAnnotationsProvider);
    final bundle =
        stateMap[widget.circularId] ?? const CircularAnnotationsState();
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Annotations & Notes',
                        style: AppTextStyles.title2(brightness),
                      ),
                      Text(
                        'Swipe left to delete · Tap to jump to page',
                        style: AppTextStyles.caption(brightness),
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
                    minimumSize: const Size(32, 32),
                    padding: const EdgeInsets.all(6),
                  ),
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 15,
                    color: AppColors.textSecondary(brightness),
                  ),
                ),
              ],
            ),
          ),

          // Segmented control: Highlights | Notes
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<_AnnotationTab>(
                groupValue: _tab,
                thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                backgroundColor: AppColors.neutralFill(brightness),
                onValueChanged: (value) {
                  if (value == null) return;
                  AppHaptics.light();
                  setState(() => _tab = value);
                },
                children: {
                  _AnnotationTab.highlights: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Highlights (${bundle.highlights.length})',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                  _AnnotationTab.notes: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Notes (${bundle.notes.length})',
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

          const SizedBox(height: 12),

          Flexible(
            child: _tab == _AnnotationTab.highlights
                ? _buildHighlightsList(bundle.highlights, bottomPadding)
                : _buildNotesList(bundle.notes, bottomPadding),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightsList(
    List<PdfHighlightModel> items,
    double bottomPadding,
  ) {
    final brightness = Theme.of(context).brightness;
    if (items.isEmpty) {
      return _EmptyState(
        icon: CupertinoIcons.pencil_outline,
        title: 'No highlights yet',
        subtitle:
            'Enable Highlight Mode or select text in the PDF to mark key clauses.',
        bottomPadding: bottomPadding,
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding + 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        return Dismissible(
          key: ValueKey(item.id),
          direction: DismissDirection.endToStart,
          background: _DeleteBackground(brightness: brightness),
          onDismissed: (_) {
            AppHaptics.medium();
            ref.read(pdfAnnotationsProvider.notifier).deleteHighlight(
                  widget.circularId,
                  item.id,
                );
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                AppHaptics.light();
                Navigator.of(context).pop();
                widget.onJumpToPage(item.pageNumber);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.secondaryCard(brightness),
                  borderRadius: BorderRadius.circular(16),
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
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item.color.swatch,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Page ${item.pageNumber}',
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(brightness),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTime(item.createdAt),
                          style: AppTextStyles.caption(brightness),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => _attachNoteDialog(item),
                          child: Text(
                            item.note != null ? 'Edit note' : '+ Note',
                            style: AppTextStyles.caption(brightness).copyWith(
                              color: AppColors.accent(brightness),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: item.color.swatch,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        item.snippet,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(brightness).copyWith(
                          fontSize: 14,
                          height: 1.38,
                        ),
                      ),
                    ),
                    if (item.note != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Note: ${item.note!}',
                        style: AppTextStyles.caption(brightness).copyWith(
                          color: AppColors.textSecondary(brightness),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotesList(List<PdfNoteModel> items, double bottomPadding) {
    final brightness = Theme.of(context).brightness;
    if (items.isEmpty) {
      return _EmptyState(
        icon: CupertinoIcons.doc_text,
        title: 'No page notes yet',
        subtitle:
            'Tap "Add Page Note" in the floating bottom bar to pin compliance reminders.',
        bottomPadding: bottomPadding,
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding + 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        return Dismissible(
          key: ValueKey(item.id),
          direction: DismissDirection.endToStart,
          background: _DeleteBackground(brightness: brightness),
          onDismissed: (_) {
            AppHaptics.medium();
            ref.read(pdfAnnotationsProvider.notifier).deleteNote(
                  widget.circularId,
                  item.id,
                );
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                AppHaptics.light();
                Navigator.of(context).pop();
                widget.onJumpToPage(item.pageNumber);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.secondaryCard(brightness),
                  borderRadius: BorderRadius.circular(16),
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
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item.color.swatch,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Page ${item.pageNumber}',
                          style: AppTextStyles.caption(brightness).copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(brightness),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTime(item.createdAt),
                          style: AppTextStyles.caption(brightness),
                        ),
                        if (item.linkedHighlightId != null) ...[
                          const Spacer(),
                          Text(
                            'Linked',
                            style: AppTextStyles.caption(brightness).copyWith(
                              color: AppColors.accent(brightness),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.content,
                      style: AppTextStyles.body(brightness).copyWith(
                        fontSize: 14.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(
        color: AppColors.negative(brightness),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(CupertinoIcons.trash, color: Colors.white, size: 20),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.bottomPadding,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: EdgeInsets.fromLTRB(28, 28, 28, bottomPadding + 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 30, color: AppColors.textTertiary(brightness)),
          const SizedBox(height: 10),
          Text(title, style: AppTextStyles.headline(brightness)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.callout(brightness),
          ),
        ],
      ),
    );
  }
}
