import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_modal_sheet.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../ai_summary/presentation/ai_summary_sheet.dart';
import '../../circulars/models/circular_model.dart';
import '../../saved/providers/offline_cache_provider.dart';
import '../data/pdf_asset_resolver.dart';
import '../models/pdf_annotation_models.dart';
import '../providers/pdf_annotations_provider.dart';
import 'widgets/annotations_sheet.dart';

/// Opens the built-in frosted-glass PDF Viewer & Annotation suite.
Future<void> pushPdfViewer(BuildContext context, CircularModel circular) {
  AppHaptics.light();
  return Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => PdfViewerScreen(circular: circular),
    ),
  );
}

/// Inverted color matrix for eye-comfort Dark Invert reading mode on white PDFs.
const List<double> _darkInvertMatrix = <double>[
  -0.90, 0, 0, 0, 232,
  0, -0.90, 0, 0, 232,
  0, 0, -0.90, 0, 236,
  0, 0, 0, 1, 0,
];

class PdfViewerScreen extends ConsumerStatefulWidget {
  const PdfViewerScreen({super.key, required this.circular});

  final CircularModel circular;

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();
  PdfTextSearchResult _searchResult = PdfTextSearchResult();

  bool _showChrome = true;
  bool _darkInvertMode = false;
  bool _highlightMode = false;
  bool _showSearchBar = false;
  HighlightPaletteColor _selectedColor = HighlightPaletteColor.yellow;

  int _currentPage = 1;
  int _totalPages = 1;
  String? _selectedText;
  PdfTextSelectionChangedDetails? _lastSelection;

  @override
  void initState() {
    super.initState();
    _totalPages = widget.circular.pageCount;
    Future.microtask(() {
      if (!mounted) return;
      ref.read(pdfAnnotationsProvider.notifier).ensureLoaded(widget.circular.id);
    });
  }

  @override
  void dispose() {
    _searchResult.clear();
    _searchController.dispose();
    _pdfController.dispose();
    super.dispose();
  }

  void _toggleChrome() {
    if (_showSearchBar) return;
    AppHaptics.selection();
    setState(() => _showChrome = !_showChrome);
  }

  void _runSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _searchResult.clear();
      setState(() {});
      return;
    }
    _searchResult.clear();
    _searchResult = _pdfController.searchText(trimmed);
    _searchResult.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  Future<void> _saveHighlight(
    HighlightPaletteColor color, {
    String? snippetOverride,
    bool promptNote = false,
  }) async {
    final snippet = (snippetOverride ?? _selectedText ?? '').trim();
    if (snippet.isEmpty) {
      showIosToast(
        context,
        message: 'Select text in the PDF to highlight',
        icon: CupertinoIcons.hand_point_left,
      );
      return;
    }

    String? attachedNote;
    if (promptNote) {
      attachedNote = await _promptNoteText(
        title: 'Highlight Note',
        hint: 'Add a note for this highlighted clause…',
      );
    }

    AppHaptics.light();
    await ref.read(pdfAnnotationsProvider.notifier).addHighlight(
          circularId: widget.circular.id,
          pageNumber: _currentPage,
          snippet: snippet,
          color: color,
          note: attachedNote,
        );

    _pdfController.clearSelection();
    if (!mounted) return;
    setState(() {
      _selectedColor = color;
      _selectedText = null;
      _lastSelection = null;
    });
    showIosToast(
      context,
      message: 'Highlighted in ${color.label} (Page $_currentPage)',
      icon: CupertinoIcons.checkmark_circle_fill,
    );
  }

  Future<void> _addPageNote() async {
    AppHaptics.light();
    final content = await _promptNoteText(
      title: 'Add Note · Page $_currentPage',
      hint: 'Write a compliance reminder or memo for this page…',
    );
    if (content == null || content.trim().isEmpty || !mounted) return;

    await ref.read(pdfAnnotationsProvider.notifier).addPageNote(
          circularId: widget.circular.id,
          pageNumber: _currentPage,
          content: content,
          color: _selectedColor,
        );
    if (!mounted) return;
    showIosToast(
      context,
      message: 'Note pinned to Page $_currentPage',
      icon: CupertinoIcons.pin_fill,
    );
  }

  Future<String?> _promptNoteText({
    required String title,
    required String hint,
  }) async {
    final controller = TextEditingController();
    final result = await showIosModalSheet<String>(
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
              Text(title, style: AppTextStyles.title2(brightness)),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: controller,
                maxLines: 4,
                autofocus: true,
                placeholder: hint,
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
    return result;
  }

  Future<void> _showPageJumpDialog() async {
    AppHaptics.light();
    final controller = TextEditingController(text: '$_currentPage');
    final target = await showCupertinoDialog<int>(
      context: context,
      builder: (dialogCtx) {
        return CupertinoAlertDialog(
          title: const Text('Jump to Page'),
          content: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CupertinoTextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              placeholder: '1 – $_totalPages',
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                Navigator.of(dialogCtx).pop(parsed);
              },
              child: const Text('Go'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (target != null && target >= 1 && target <= _totalPages) {
      _pdfController.jumpToPage(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    final bundle = ref.watch(pdfAnnotationsProvider)[widget.circular.id] ??
        const CircularAnnotationsState();
    final cachedEntry = ref.watch(
      offlineCacheProvider.select((s) => s.entryFor(widget.circular.id)),
    );
    final cachedFile =
        cachedEntry != null ? File(cachedEntry.localFilePath) : null;
    final hasLocalCache = cachedFile != null && cachedFile.existsSync();
    final assetPath = PdfAssetResolver.resolve(widget.circular);

    void onLoaded(PdfDocumentLoadedDetails details) {
      if (!mounted) return;
      setState(() => _totalPages = details.document.pages.count);
    }

    void onPage(PdfPageChangedDetails details) {
      if (!mounted) return;
      setState(() => _currentPage = details.newPageNumber);
    }

    void onSelection(PdfTextSelectionChangedDetails details) {
      if (!mounted) return;
      final text = details.selectedText?.trim();
      setState(() {
        _lastSelection = details;
        _selectedText = (text != null && text.isNotEmpty) ? text : null;
      });
    }

    void onPdfTap(PdfGestureDetails _) {
      if (_lastSelection?.selectedText == null ||
          _lastSelection!.selectedText!.isEmpty) {
        _toggleChrome();
      }
    }

    final pdfWidget = hasLocalCache
        ? SfPdfViewer.file(
            cachedFile,
            controller: _pdfController,
            canShowScrollHead: false,
            canShowScrollStatus: false,
            canShowPaginationDialog: false,
            enableTextSelection: true,
            pageLayoutMode: PdfPageLayoutMode.continuous,
            onDocumentLoaded: onLoaded,
            onPageChanged: onPage,
            onTextSelectionChanged: onSelection,
            onTap: onPdfTap,
          )
        : SfPdfViewer.asset(
            assetPath,
            controller: _pdfController,
            canShowScrollHead: false,
            canShowScrollStatus: false,
            canShowPaginationDialog: false,
            enableTextSelection: true,
            pageLayoutMode: PdfPageLayoutMode.continuous,
            onDocumentLoaded: onLoaded,
            onPageChanged: onPage,
            onTextSelectionChanged: onSelection,
            onTap: onPdfTap,
          );

    return Scaffold(
      backgroundColor: _darkInvertMode
          ? const Color(0xFF0E0E10)
          : AppColors.background(brightness),
      body: Stack(
        children: [
          // Main 60fps PDF Canvas with optional Dark Invert Reading Mode
          Positioned.fill(
            child: _darkInvertMode
                ? ColorFiltered(
                    colorFilter: const ColorFilter.matrix(_darkInvertMatrix),
                    child: pdfWidget,
                  )
                : pdfWidget,
          ),

          // Animated Top Frosted Glass Toolbar
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            top: _showChrome ? 0 : -(topPadding + 130),
            left: 0,
            right: 0,
            child: GlassContainer(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(22),
              ),
              blurSigma: 26,
              padding: EdgeInsets.fromLTRB(10, topPadding + 6, 10, 10),
              backgroundColor: isDark
                  ? const Color(0xD9161618)
                  : const Color(0xDEFFFFFF),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () {
                          AppHaptics.light();
                          Navigator.of(context).pop();
                        },
                        icon: Icon(
                          CupertinoIcons.back,
                          size: 22,
                          color: accent,
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: _showPageJumpDialog,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.circular.circularNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.headline(brightness)
                                    .copyWith(fontSize: 14.5),
                              ),
                              Text(
                                'Page $_currentPage of $_totalPages · Tap to jump',
                                style: AppTextStyles.caption(brightness)
                                    .copyWith(fontSize: 10.5),
                              ),
                              if (hasLocalCache) ...[
                                const SizedBox(height: 3),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: emerald.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        CupertinoIcons.checkmark_circle_fill,
                                        size: 10,
                                        color: emerald,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'Offline Ready',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: emerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Search inside PDF',
                        onPressed: () {
                          AppHaptics.light();
                          setState(() {
                            _showSearchBar = !_showSearchBar;
                            if (!_showSearchBar) {
                              _searchController.clear();
                              _searchResult.clear();
                            }
                          });
                        },
                        icon: Icon(
                          CupertinoIcons.search,
                          size: 20,
                          color: _showSearchBar
                              ? accent
                              : AppColors.textPrimary(brightness),
                        ),
                      ),
                      // Annotations Drawer with count badge
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconButton(
                            tooltip: 'Annotations & Notes',
                            onPressed: () => showAnnotationsSheet(
                              context,
                              circularId: widget.circular.id,
                              onJumpToPage: (page) =>
                                  _pdfController.jumpToPage(page),
                            ),
                            icon: Icon(
                              CupertinoIcons.list_bullet_below_rectangle,
                              size: 20,
                              color: AppColors.textPrimary(brightness),
                            ),
                          ),
                          if (bundle.totalCount > 0)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${bundle.totalCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Reading Mode (Dark Invert)',
                        onPressed: () {
                          AppHaptics.light();
                          setState(() => _darkInvertMode = !_darkInvertMode);
                        },
                        icon: Icon(
                          _darkInvertMode
                              ? CupertinoIcons.moon_fill
                              : CupertinoIcons.sun_max,
                          size: 20,
                          color: _darkInvertMode
                              ? AppColors.systemIndigoDark
                              : AppColors.textPrimary(brightness),
                        ),
                      ),
                    ],
                  ),
                  if (_showSearchBar) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: CupertinoSearchTextField(
                            controller: _searchController,
                            autofocus: true,
                            placeholder: 'Search inside PDF…',
                            onSubmitted: _runSearch,
                            onChanged: _runSearch,
                            style: AppTextStyles.body(brightness),
                          ),
                        ),
                        if (_searchResult.hasResult) ...[
                          const SizedBox(width: 6),
                          Text(
                            '${_searchResult.currentInstanceIndex}/${_searchResult.totalInstanceCount}',
                            style: AppTextStyles.caption(brightness).copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(CupertinoIcons.chevron_up, size: 17),
                            onPressed: () => _searchResult.previousInstance(),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(CupertinoIcons.chevron_down, size: 17),
                            onPressed: () => _searchResult.nextInstance(),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Floating Highlighter Color Palette (shown when Highlight Mode or text selected)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            bottom: (_showChrome && (_highlightMode || _selectedText != null))
                ? (bottomPadding > 0 ? bottomPadding + 78 : 86)
                : -90,
            left: 20,
            right: 20,
            child: Center(
              child: GlassContainer(
                borderRadius: BorderRadius.circular(999),
                blurSigma: 24,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                backgroundColor: isDark
                    ? const Color(0xE6222225)
                    : const Color(0xEBFFFFFF),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in HighlightPaletteColor.values) ...[
                      GestureDetector(
                        onTap: () {
                          if (_selectedText != null) {
                            _saveHighlight(c);
                          } else {
                            AppHaptics.light();
                            setState(() => _selectedColor = c);
                          }
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: c.swatch,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _selectedColor == c
                                  ? AppColors.textPrimary(brightness)
                                  : Colors.white.withValues(alpha: 0.6),
                              width: _selectedColor == c ? 2.5 : 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_selectedText != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 1,
                        height: 20,
                        color: AppColors.border(brightness),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () =>
                            _saveHighlight(_selectedColor, promptNote: true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.plus_bubble_fill,
                                size: 17,
                                color: accent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Note',
                                style: AppTextStyles.caption(brightness)
                                    .copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Floating Bottom Glassmorphic Action Pill
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            bottom: _showChrome
                ? (bottomPadding > 0 ? bottomPadding + 10 : 18)
                : -110,
            left: 16,
            right: 16,
            child: GlassContainer(
              borderRadius: BorderRadius.circular(32),
              blurSigma: 26,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              backgroundColor: isDark
                  ? const Color(0xDF1C1C1E)
                  : const Color(0xE8FFFFFF),
              child: Row(
                children: [
                  Expanded(
                    child: _PillActionButton(
                      icon: CupertinoIcons.pencil_outline,
                      label: 'Highlight',
                      active: _highlightMode,
                      color: _highlightMode
                          ? _selectedColor.swatch
                          : AppColors.textPrimary(brightness),
                      onTap: () {
                        AppHaptics.light();
                        setState(() => _highlightMode = !_highlightMode);
                      },
                    ),
                  ),
                  Expanded(
                    child: _PillActionButton(
                      icon: CupertinoIcons.plus_bubble,
                      label: 'Add Note',
                      color: accent,
                      onTap: _addPageNote,
                    ),
                  ),
                  Expanded(
                    child: _PillActionButton(
                      icon: CupertinoIcons.sparkles,
                      label: 'AI Summarize',
                      color: emerald,
                      onTap: () => showAiSummarySheet(
                        context,
                        circular: widget.circular,
                      ),
                    ),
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

class _PillActionButton extends StatelessWidget {
  const _PillActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(brightness),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
