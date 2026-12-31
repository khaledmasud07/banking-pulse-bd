import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_modal_sheet.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../ai_summary/presentation/ai_summary_sheet.dart';
import '../../circulars/models/circular_model.dart';
import '../../saved/presentation/portal_webview_screen.dart';
import '../../saved/providers/offline_cache_provider.dart';
import '../data/pdf_asset_resolver.dart';
import '../models/pdf_annotation_models.dart';
import '../providers/pdf_annotations_provider.dart';
import 'widgets/annotations_sheet.dart';

/// Opens the Google Drive-style built-in frosted-glass PDF Viewer.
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
  bool _isStreamingPdf = false;
  bool _isFastScrolling = false;
  bool _networkLoadFailed = false;
  bool _useWebViewFallback = false;
  WebViewController? _fallbackWebController;
  double _webViewProgress = 0.1;
  final Set<String> _interceptedPdfUrls = <String>{};
  String? _remoteErrorReason;
  double? _downloadProgress;
  HighlightPaletteColor _selectedColor = HighlightPaletteColor.yellow;

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Future<void> _loadInterceptedPdf(String rawUrl) async {
    final cleanUrl = OfflineCacheService.sanitizePdfUrl(rawUrl);
    if (!mounted ||
        cleanUrl.isEmpty ||
        !_interceptedPdfUrls.add(cleanUrl)) {
      return;
    }

    setState(() {
      _useWebViewFallback = false;
      _networkLoadFailed = false;
      _isStreamingPdf = true;
      _remoteErrorReason = null;
      _downloadProgress = 0.1;
    });

    final saved = await ref.read(offlineCacheProvider.notifier).cacheCircular(
      widget.circular,
      remoteUrl: cleanUrl,
      onProgress: (p) {
        if (!mounted) return;
        setState(() => _downloadProgress = p.clamp(0.05, 1.0));
      },
    );

    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _isStreamingPdf = false;
        _downloadProgress = null;
        _useWebViewFallback = false;
      });
    } else {
      final err = ref.read(offlineCacheProvider).errorFor(widget.circular.id);
      setState(() {
        _isStreamingPdf = false;
        _downloadProgress = null;
        _remoteErrorReason = err;
        _useWebViewFallback = _fallbackWebController != null;
      });
    }
  }

  void _activateWebViewFallback(String targetUrl) {
    if (_isTestBinding || !mounted) return;
    final cleanUrl = OfflineCacheService.sanitizePdfUrl(targetUrl);
    final isBbMps = widget.circular.id.startsWith('mps_') ||
        cleanUrl.contains('bb.org.bd');
    final webTarget = isBbMps && cleanUrl.toLowerCase().contains('.pdf')
        ? 'https://www.bb.org.bd/en/index.php/monetaryactivity/monetarypolicy'
        : cleanUrl;

    late final WebViewController controller;
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() => _webViewProgress = (p / 100).clamp(0.05, 1.0));
          },
          onNavigationRequest: (request) {
            final nextUrl = request.url.trim();
            if (nextUrl.toLowerCase().contains('.pdf') &&
                !_interceptedPdfUrls.contains(
                  OfflineCacheService.sanitizePdfUrl(nextUrl),
                )) {
              _loadInterceptedPdf(nextUrl);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (loadedUrl) async {
            if (!mounted) return;
            try {
              final rawResult = await controller.runJavaScriptReturningResult(
                """
                (function() {
                  var el = document.querySelector('iframe[src*=".pdf"], embed[src*=".pdf"], object[data*=".pdf"]');
                  if (el) return el.src || el.data || '';
                  var links = document.querySelectorAll('a[href*=".pdf"]');
                  for (var i = 0; i < links.length; i++) {
                    if (links[i].href && links[i].href.toLowerCase().indexOf('mps') !== -1) {
                      return links[i].href;
                    }
                  }
                  return '';
                })();
                """,
              );
              final extracted =
                  rawResult.toString().replaceAll('"', '').trim();
              if (extracted.startsWith('http') &&
                  extracted.toLowerCase().contains('.pdf') &&
                  !_interceptedPdfUrls.contains(
                    OfflineCacheService.sanitizePdfUrl(extracted),
                  )) {
                await _loadInterceptedPdf(extracted);
              }
            } catch (_) {
              // Keep WebView visible if DOM probe returns nothing.
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(webTarget));

    setState(() {
      _fallbackWebController = controller;
      _useWebViewFallback = true;
      _networkLoadFailed = true;
    });
  }

  int _currentPage = 1;
  int _totalPages = 1;
  int? _verifiedTotalPages;
  String? _selectedText;
  PdfTextSelectionChangedDetails? _lastSelection;

  @override
  void initState() {
    super.initState();
    final knownPages =
        ref.read(offlineCacheProvider).verifiedPageCountFor(widget.circular.id) ??
            widget.circular.pageCount;
    if (knownPages != null && knownPages > 0) {
      _verifiedTotalPages = knownPages;
      _totalPages = knownPages;
    }
    Future.microtask(() async {
      if (!mounted) return;
      ref.read(pdfAnnotationsProvider.notifier).ensureLoaded(widget.circular.id);
      await _prepareRemotePdfIfNeeded();
    });
  }

  Future<void> _prepareRemotePdfIfNeeded() async {
    final cacheState = ref.read(offlineCacheProvider);
    final cached = cacheState.entryFor(widget.circular.id);
    if (cached != null) {
      final file = File(cached.localFilePath);
      if (await file.exists() && await file.length() > 0) {
        return;
      }
    }

    final remoteUrl = widget.circular.pdfUrl?.trim();
    if (remoteUrl == null || !remoteUrl.startsWith('http')) {
      return;
    }

    if (!mounted) return;
    setState(() {
      _isStreamingPdf = true;
      _networkLoadFailed = false;
      _remoteErrorReason = null;
      _downloadProgress = 0.08;
    });

    final saved = await ref.read(offlineCacheProvider.notifier).cacheCircular(
      widget.circular,
      onProgress: (p) {
        if (!mounted) return;
        setState(() => _downloadProgress = p.clamp(0.05, 1.0));
      },
    );

    if (!mounted) return;
    final err = saved == null
        ? ref.read(offlineCacheProvider).errorFor(widget.circular.id)
        : null;
    setState(() {
      _isStreamingPdf = false;
      _downloadProgress = null;
      _remoteErrorReason = err;
    });
    final isDirectPdfUrl = remoteUrl.toLowerCase().contains('.pdf') ||
        remoteUrl.contains('supabase.co/storage');
    if (saved == null &&
        !isDirectPdfUrl &&
        OfflineCacheService.isConnectionOrWafFailure(err) &&
        remoteUrl.contains('bb.org.bd')) {
      _activateWebViewFallback(remoteUrl);
    }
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

  Future<void> _toggleBookmarkAndOfflineSave() async {
    AppHaptics.light();
    final cacheNotifier = ref.read(offlineCacheProvider.notifier);
    final bookmarksNotifier = ref.read(bookmarksProvider.notifier);
    final isCached = ref.read(offlineCacheProvider).isCached(widget.circular.id);

    if (!isCached) {
      final saved = await cacheNotifier.cacheCircular(widget.circular);
      if (!ref.read(bookmarksProvider).isCircularSaved(widget.circular.id)) {
        bookmarksNotifier.toggleCircular(widget.circular.id);
      }
      if (!mounted) return;
      showIosToast(
        context,
        message: saved != null
            ? 'Saved offline (${saved.formattedSize})'
            : 'Saved to Bookmarks',
        icon: CupertinoIcons.checkmark_circle_fill,
      );
    } else {
      final added = bookmarksNotifier.toggleCircular(widget.circular.id);
      if (!mounted) return;
      showIosToast(
        context,
        message: added ? 'Bookmarked (Offline Ready)' : 'Removed from Bookmarks',
        icon: added ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
      );
    }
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

  Future<void> _openInExternalBrowser(String rawUrl) async {
    AppHaptics.light();
    final uri = Uri.tryParse(OfflineCacheService.sanitizePdfUrl(rawUrl));
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      showIosToast(
        context,
        message: 'Could not launch external browser',
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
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

    final bundle = ref.watch(pdfAnnotationsProvider)[widget.circular.id] ??
        const CircularAnnotationsState();
    final cachedEntry = ref.watch(
      offlineCacheProvider.select((s) => s.entryFor(widget.circular.id)),
    );
    final isBookmarked = ref.watch(
      bookmarksProvider.select((s) => s.isCircularSaved(widget.circular.id)),
    );
    final cachedFile =
        cachedEntry != null ? File(cachedEntry.localFilePath) : null;
    final hasLocalCache = cachedFile != null &&
        cachedFile.existsSync() &&
        cachedFile.lengthSync() > 0;
    final rawRemoteUrl = widget.circular.pdfUrl?.trim();
    final hasRemoteUrl =
        rawRemoteUrl != null && rawRemoteUrl.startsWith('http');
    final remoteUrl =
        hasRemoteUrl ? OfflineCacheService.sanitizePdfUrl(rawRemoteUrl) : null;
    final assetPath = PdfAssetResolver.resolve(widget.circular);

    void onLoaded(PdfDocumentLoadedDetails details) {
      if (!mounted) return;
      final actualPages = math.max(1, details.document.pages.count);
      ref
          .read(offlineCacheProvider.notifier)
          .recordVerifiedPageCount(widget.circular.id, actualPages);
      setState(() {
        _totalPages = actualPages;
        _verifiedTotalPages = actualPages;
        _networkLoadFailed = false;
        _remoteErrorReason = null;
      });
    }

    void onPage(PdfPageChangedDetails details) {
      if (!mounted) return;
      setState(() => _currentPage = details.newPageNumber);
    }

    void onSelection(PdfTextSelectionChangedDetails details) {
      if (!mounted) return;
      final text = details.selectedText?.trim();
      final next = (text != null && text.isNotEmpty) ? text : null;
      if (_selectedText == next && _lastSelection == details) return;
      if (_selectedText == null && next == null) {
        _lastSelection = details;
        return;
      }
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _lastSelection = details;
            _selectedText = next;
          });
        });
        return;
      }
      setState(() {
        _lastSelection = details;
        _selectedText = next;
      });
    }

    void onPdfTap(PdfGestureDetails _) {
      if (_lastSelection?.selectedText == null ||
          _lastSelection!.selectedText!.isEmpty) {
        _toggleChrome();
      }
    }

    Widget pdfWidget;
    if (_isStreamingPdf) {
      pdfWidget = _InAppPdfLoadingRing(
        circularNumber: widget.circular.circularNumber,
        progress: _downloadProgress,
      );
    } else if (_useWebViewFallback && _fallbackWebController != null) {
      pdfWidget = Column(
        children: [
          if (_webViewProgress < 1.0)
            LinearProgressIndicator(
              value: _webViewProgress,
              minHeight: 2.5,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          Expanded(
            child: WebViewWidget(controller: _fallbackWebController!),
          ),
        ],
      );
    } else if (hasLocalCache) {
      pdfWidget = SfPdfViewer.file(
        cachedFile,
        controller: _pdfController,
        canShowScrollHead: false,
        canShowScrollStatus: false,
        canShowPaginationDialog: false,
        enableTextSelection: true,
        enableDoubleTapZooming: true,
        maxZoomLevel: 4.0,
        scrollDirection: PdfScrollDirection.vertical,
        pageLayoutMode: PdfPageLayoutMode.continuous,
        onDocumentLoaded: onLoaded,
        onPageChanged: onPage,
        onTextSelectionChanged: onSelection,
        onTap: onPdfTap,
      );
    } else if (remoteUrl != null && !_networkLoadFailed) {
      pdfWidget = SfPdfViewer.network(
        remoteUrl,
        headers: OfflineCacheService.headersForUrl(remoteUrl),
        controller: _pdfController,
        canShowScrollHead: false,
        canShowScrollStatus: false,
        canShowPaginationDialog: false,
        enableTextSelection: true,
        enableDoubleTapZooming: true,
        maxZoomLevel: 4.0,
        scrollDirection: PdfScrollDirection.vertical,
        pageLayoutMode: PdfPageLayoutMode.continuous,
        onDocumentLoaded: onLoaded,
        onDocumentLoadFailed: (details) {
          if (!mounted) return;
          final msg = details.description;
          final isDirectPdfUrl = remoteUrl.toLowerCase().contains('.pdf') ||
              remoteUrl.contains('supabase.co/storage');
          if (!isDirectPdfUrl &&
              (OfflineCacheService.isConnectionOrWafFailure(msg) ||
                  remoteUrl.contains('bb.org.bd'))) {
            setState(() {
              _networkLoadFailed = true;
              _remoteErrorReason ??= msg;
            });
            _activateWebViewFallback(remoteUrl);
            return;
          }
          setState(() {
            _networkLoadFailed = true;
            _remoteErrorReason ??= msg;
          });
        },
        onPageChanged: onPage,
        onTextSelectionChanged: onSelection,
        onTap: onPdfTap,
      );
    } else if (widget.circular.isMaster || hasRemoteUrl) {
      final isBudgetDoc = widget.circular.id.startsWith('budget_') ||
          (remoteUrl?.contains('oraclecloud') ?? false) ||
          (remoteUrl?.contains('mof.gov.bd') ?? false);
      pdfWidget = _OfficialPdfOfflineCard(
        circularNumber: widget.circular.circularNumber,
        errorDetail: _remoteErrorReason,
        portalLabel: isBudgetDoc
            ? 'Open Official MoF Budget Portal'
            : 'Open Official BB Portal',
        onRetry: _prepareRemotePdfIfNeeded,
        onOpenPortal: () {
          AppHaptics.light();
          pushPortalWebView(
            context,
            title: isBudgetDoc
                ? 'Ministry of Finance Budget Portal'
                : 'Bangladesh Bank MPS Portal',
            url: isBudgetDoc
                ? 'https://mof.gov.bd/pages/budget-mofs?filters=%7B%22budget_category%22%3A%2269402ff43a9d8304af772aad%22%7D'
                : 'https://www.bb.org.bd/en/index.php/monetaryactivity/monetarypolicy',
          );
        },
        onOpenExternal: remoteUrl != null
            ? () => _openInExternalBrowser(remoteUrl)
            : null,
      );
    } else {
      pdfWidget = SfPdfViewer.asset(
        assetPath,
        controller: _pdfController,
        canShowScrollHead: false,
        canShowScrollStatus: false,
        canShowPaginationDialog: false,
        enableTextSelection: true,
        enableDoubleTapZooming: true,
        maxZoomLevel: 4.0,
        scrollDirection: PdfScrollDirection.vertical,
        pageLayoutMode: PdfPageLayoutMode.continuous,
        onDocumentLoaded: onLoaded,
        onPageChanged: onPage,
        onTextSelectionChanged: onSelection,
        onTap: onPdfTap,
      );
    }

    return Scaffold(
      backgroundColor: _darkInvertMode
          ? const Color(0xFF0E0E10)
          : AppColors.background(brightness),
      body: Column(
        children: [
          // Top Frosted Header sits strictly ABOVE the PDF viewport so zero
          // lines on Page 1 are ever overlapped or obscured.
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutExpo,
            child: _showChrome
                ? GlassContainer(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                    blurSigma: 26,
                    padding: EdgeInsets.fromLTRB(
                      6,
                      MediaQuery.paddingOf(context).top + 4,
                      6,
                      8,
                    ),
                    backgroundColor: isDark
                        ? const Color(0xEB161618)
                        : const Color(0xF5FFFFFF),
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
                                  const SizedBox(height: 1),
                                  Row(
                                    children: [
                                      Text(
                                        widget.circular.formattedIssueDate,
                                        style: AppTextStyles.caption(brightness)
                                            .copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      if (hasLocalCache) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                emerald.withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                CupertinoIcons
                                                    .checkmark_circle_fill,
                                                size: 9.5,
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
                                ],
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
                            IconButton(
                              tooltip: hasLocalCache
                                  ? 'Bookmark (Offline Ready)'
                                  : 'Save Offline & Bookmark',
                              onPressed: _toggleBookmarkAndOfflineSave,
                              icon: Icon(
                                (isBookmarked || hasLocalCache)
                                    ? CupertinoIcons.bookmark_fill
                                    : CupertinoIcons.bookmark,
                                size: 20,
                                color: (isBookmarked || hasLocalCache)
                                    ? accent
                                    : AppColors.textPrimary(brightness),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Reading Mode (Dark Invert)',
                              onPressed: () {
                                AppHaptics.light();
                                setState(
                                    () => _darkInvertMode = !_darkInvertMode);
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
                            if (remoteUrl != null)
                              IconButton(
                                tooltip: 'Open in External Browser',
                                onPressed: () =>
                                    _openInExternalBrowser(remoteUrl),
                                icon: Icon(
                                  CupertinoIcons.compass,
                                  size: 20,
                                  color: AppColors.textPrimary(brightness),
                                ),
                              ),
                          ],
                        ),
                        if (_showSearchBar) ...[
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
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
                                    style: AppTextStyles.caption(brightness)
                                        .copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      CupertinoIcons.chevron_up,
                                      size: 17,
                                    ),
                                    onPressed: () =>
                                        _searchResult.previousInstance(),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      CupertinoIcons.chevron_down,
                                      size: 17,
                                    ),
                                    onPressed: () =>
                                        _searchResult.nextInstance(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : SizedBox(height: MediaQuery.paddingOf(context).top),
          ),

          // Dedicated unobstructed PDF Viewport with comfortable horizontal margins
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _darkInvertMode
                        ? ColorFiltered(
                            colorFilter:
                                const ColorFilter.matrix(_darkInvertMatrix),
                            child: pdfWidget,
                          )
                        : pdfWidget,
                  ),
                ),

                // Separate compact floating Page Counter pill (`1 / 18`)
                Positioned(
                  top: 10,
                  left: 14,
                  child: GestureDetector(
                    onTap: _showPageJumpDialog,
                    child: GlassContainer(
                      borderRadius: BorderRadius.circular(999),
                      blurSigma: 18,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      backgroundColor: isDark
                          ? const Color(0xCC1C1C1E)
                          : const Color(0xE6FFFFFF),
                      child: Text(
                        _verifiedTotalPages != null
                            ? '$_currentPage / $_verifiedTotalPages'
                            : 'Page $_currentPage',
                        style: AppTextStyles.caption(brightness).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(brightness),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),

                // Google Drive-style Right-Edge Draggable Fast-Scroll Thumb
                if (!_isStreamingPdf && _totalPages > 1)
                  Positioned(
                    top: 18,
                    bottom: 18,
                    right: 4,
                    child: _FastScrollThumb(
                      currentPage: _currentPage,
                      totalPages: _totalPages,
                      isDragging: _isFastScrolling,
                      onDragStateChanged: (dragging) {
                        setState(() => _isFastScrolling = dragging);
                      },
                      onJumpToPage: (page) {
                        if (page != _currentPage) {
                          AppHaptics.selection();
                          _pdfController.jumpToPage(page);
                        }
                      },
                    ),
                  ),

                // Floating Highlighter Color Palette
                if (_showChrome && (_highlightMode || _selectedText != null))
                  Positioned(
                    bottom: 10,
                    left: 20,
                    right: 20,
                    child: Center(
                      child: GlassContainer(
                        borderRadius: BorderRadius.circular(999),
                        blurSigma: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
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
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 4),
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
                                onTap: () => _saveHighlight(
                                  _selectedColor,
                                  promptNote: true,
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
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
              ],
            ),
          ),

          // Non-truncated Bottom Action Bar sitting cleanly below the PDF canvas
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutExpo,
            child: _showChrome
                ? SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                      child: GlassContainer(
                        borderRadius: BorderRadius.circular(24),
                        blurSigma: 26,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        backgroundColor: isDark
                            ? const Color(0xDF1C1C1E)
                            : const Color(0xE8FFFFFF),
                        child: Row(
                          children: [
                            Expanded(
                              child: _PillActionButton(
                                icon: CupertinoIcons.sparkles,
                                label: 'AI Summary',
                                color: emerald,
                                onTap: () => showAiSummarySheet(
                                  context,
                                  circular: widget.circular,
                                ),
                              ),
                            ),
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
                                  setState(
                                      () => _highlightMode = !_highlightMode);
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
                                icon: CupertinoIcons.list_bullet_below_rectangle,
                                label: bundle.totalCount > 0
                                    ? 'Notes (${bundle.totalCount})'
                                    : 'Notes',
                                color: AppColors.textPrimary(brightness),
                                onTap: () => showAnnotationsSheet(
                                  context,
                                  circularId: widget.circular.id,
                                  onJumpToPage: (page) =>
                                      _pdfController.jumpToPage(page),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _OfficialPdfOfflineCard extends StatelessWidget {
  const _OfficialPdfOfflineCard({
    required this.circularNumber,
    required this.onRetry,
    this.errorDetail,
    this.portalLabel,
    this.onOpenPortal,
    this.onOpenExternal,
  });

  final String circularNumber;
  final VoidCallback onRetry;
  final String? errorDetail;
  final String? portalLabel;
  final VoidCallback? onOpenPortal;
  final VoidCallback? onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);
    final cleanDetail = (errorDetail ?? '').trim();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          borderRadius: BorderRadius.circular(24),
          blurSigma: 24,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.cloud_download,
                size: 40,
                color: accent,
              ),
              const SizedBox(height: 12),
              Text(
                'Unable to load official PDF',
                style: AppTextStyles.headline(brightness),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                '$circularNumber requires an internet connection on first open to stream from bb.org.bd. Once loaded, it is cached for offline reading.',
                style: AppTextStyles.caption(brightness),
                textAlign: TextAlign.center,
              ),
              if (cleanDetail.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.negativeFill(brightness),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    cleanDetail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontSize: 11,
                      color: AppColors.negative(brightness),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              CupertinoButton(
                color: accent,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 10,
                ),
                onPressed: onRetry,
                child: const Text(
                  'Retry Download',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (onOpenPortal != null) ...[
                const SizedBox(height: 10),
                CupertinoButton(
                  color: AppColors.secondaryCard(brightness),
                  borderRadius: BorderRadius.circular(999),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 9,
                  ),
                  onPressed: onOpenPortal,
                  child: Text(
                    portalLabel ?? 'Open Official Portal',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
              if (onOpenExternal != null) ...[
                const SizedBox(height: 6),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  onPressed: onOpenExternal,
                  child: Text(
                    'Open in External Browser',
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: AppColors.textSecondary(brightness),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Google Drive-style draggable right-edge fast-scroll thumb with live page bubble.
class _FastScrollThumb extends StatelessWidget {
  const _FastScrollThumb({
    required this.currentPage,
    required this.totalPages,
    required this.isDragging,
    required this.onDragStateChanged,
    required this.onJumpToPage,
  });

  final int currentPage;
  final int totalPages;
  final bool isDragging;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<int> onJumpToPage;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);

    return LayoutBuilder(
      builder: (context, constraints) {
        const thumbHeight = 42.0;
        final usableHeight =
            math.max(1.0, constraints.maxHeight - thumbHeight);
        final fraction = totalPages <= 1
            ? 0.0
            : ((currentPage - 1) / (totalPages - 1)).clamp(0.0, 1.0);
        final thumbTop = fraction * usableHeight;

        void jumpFromDy(double dy) {
          final f = (dy / constraints.maxHeight).clamp(0.0, 1.0);
          final target = (f * (totalPages - 1)).round() + 1;
          onJumpToPage(target.clamp(1, totalPages));
        }

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: (d) {
            onDragStateChanged(true);
            jumpFromDy(d.localPosition.dy);
          },
          onVerticalDragUpdate: (d) => jumpFromDy(d.localPosition.dy),
          onVerticalDragEnd: (_) => onDragStateChanged(false),
          onVerticalDragCancel: () => onDragStateChanged(false),
          child: SizedBox(
            width: isDragging ? 148 : 34,
            height: constraints.maxHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: thumbTop,
                  right: 0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedOpacity(
                        opacity: isDragging ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 140),
                        child: isDragging
                            ? Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GlassContainer(
                                  borderRadius: BorderRadius.circular(999),
                                  blurSigma: 20,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    '$currentPage / $totalPages',
                                    style: AppTextStyles.caption(brightness)
                                        .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary(brightness),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: isDragging ? 18 : 12,
                        height: thumbHeight,
                        decoration: BoxDecoration(
                          color: isDragging
                              ? accent
                              : AppColors.textPrimary(brightness)
                                  .withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.65),
                            width: 1,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            CupertinoIcons.chevron_up_chevron_down,
                            size: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      enableHaptic: false,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: AppTextStyles.caption(brightness).copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(brightness),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InAppPdfLoadingRing extends StatelessWidget {
  const _InAppPdfLoadingRing({
    required this.circularNumber,
    required this.progress,
  });

  final String circularNumber;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);
    final pct = ((progress ?? 0) * 100).round();

    return Center(
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        blurSigma: 24,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 58,
              height: 58,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(58, 58),
                    painter: _IosRingPainter(
                      progress: progress ?? 0.2,
                      trackColor: AppColors.border(brightness),
                      progressColor: accent,
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: AppTextStyles.caption(brightness).copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              pct > 0 ? 'Downloading $pct%…' : 'Loading Official PDF…',
              style: AppTextStyles.headline(brightness).copyWith(fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              circularNumber,
              style: AppTextStyles.caption(brightness),
            ),
          ],
        ),
      ),
    );
  }
}

class _IosRingPainter extends CustomPainter {
  const _IosRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 4.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final activePaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.04, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _IosRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
