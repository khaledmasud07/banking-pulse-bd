import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/bookmarks_provider.dart';
import '../../../core/repositories/news_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/webview_ad_blocker.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/ios_toast.dart';
import '../../circulars/data/mock_circulars_data.dart';
import '../../circulars/models/circular_model.dart';
import '../../circulars/presentation/circular_detail_screen.dart';
import '../models/news_article_model.dart';

enum _NewsViewMode { reader, web }

/// Opens the native distraction-free in-app article reader (no external browser).
Future<void> pushNewsReader(
  BuildContext context,
  NewsArticleModel article, {
  String? heroTag,
}) {
  AppHaptics.light();
  return Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => NewsReaderScreen(article: article, heroTag: heroTag),
    ),
  );
}

class NewsReaderScreen extends ConsumerStatefulWidget {
  const NewsReaderScreen({
    super.key,
    required this.article,
    this.heroTag,
  });

  final NewsArticleModel article;
  final String? heroTag;

  @override
  ConsumerState<NewsReaderScreen> createState() => _NewsReaderScreenState();
}

class _NewsReaderScreenState extends ConsumerState<NewsReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  double _scrollProgress = 0;
  double _webProgress = 0;
  _NewsViewMode _viewMode = _NewsViewMode.reader;
  WebViewController? _webController;
  bool _cosmeticCssInjectedForLoad = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollProgress);
  }

  void _updateScrollProgress() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : (_scrollController.offset / max).clamp(0.0, 1.0);
    if ((next - _scrollProgress).abs() > 0.005) {
      setState(() => _scrollProgress = next);
    }
  }

  void _switchMode(_NewsViewMode next) {
    if (_viewMode == next) return;
    AppHaptics.light();
    if (next == _NewsViewMode.web &&
        _webController == null &&
        widget.article.sourceUrl != null) {
      final uri = Uri.tryParse(widget.article.sourceUrl!);
      if (uri != null) {
        final articleHost = uri.host;
        _webProgress = 0.08;
        _cosmeticCssInjectedForLoad = false;
        late final WebViewController controller;
        controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: (NavigationRequest request) {
                final adBlockOn = ref.read(appSettingsProvider).blockWebViewAds;
                if (adBlockOn &&
                    WebViewAdBlocker.shouldBlockRequest(
                      request.url,
                      articleHost: articleHost,
                    )) {
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              },
              onPageStarted: (_) {
                _cosmeticCssInjectedForLoad = false;
              },
              onProgress: (progress) {
                if (!mounted) return;
                setState(() => _webProgress = (progress / 100.0).clamp(0.0, 1.0));
                if (progress >= 70 &&
                    !_cosmeticCssInjectedForLoad &&
                    ref.read(appSettingsProvider).blockWebViewAds) {
                  _cosmeticCssInjectedForLoad = true;
                  controller.runJavaScript(WebViewAdBlocker.cosmeticAdBlockScript);
                }
              },
              onPageFinished: (_) {
                if (!mounted) return;
                setState(() => _webProgress = 1.0);
                if (ref.read(appSettingsProvider).blockWebViewAds) {
                  controller.runJavaScript(WebViewAdBlocker.cosmeticAdBlockScript);
                }
              },
            ),
          )
          ..loadRequest(uri);
        _webController = controller;
      }
    }
    setState(() => _viewMode = next);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollProgress);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _shareArticle(BuildContext context) async {
    AppHaptics.light();
    final a = widget.article;
    final urlPart = a.sourceUrl != null ? '\n${a.sourceUrl}' : '';
    await Clipboard.setData(
      ClipboardData(text: '${a.headline}\n— ${a.source} (${a.readTimeLabel})$urlPart'),
    );
    if (!context.mounted) return;
    showIosToast(
      context,
      message: 'Article reference copied to share',
      icon: CupertinoIcons.share,
    );
  }

  TextStyle _adaptiveBodyStyle(
    String text,
    Brightness brightness, {
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w400,
    double height = 1.62,
    Color? color,
  }) {
    final resolvedColor = color ?? AppColors.textPrimary(brightness);
    if (AppTextStyles.containsBangla(text)) {
      return GoogleFonts.notoSansBengali(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height + 0.08,
        color: resolvedColor,
      );
    }
    return AppTextStyles.body(brightness).copyWith(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: resolvedColor,
    );
  }

  List<String> get _markdownBlocks {
    final md = widget.article.contentMarkdown?.trim();
    if (md != null && md.isNotEmpty) {
      return NewsRepository.sanitizeHtmlToPlainText(md)
          .split(RegExp(r'\n\s*\n'))
          .map((b) => b.trim())
          .where((b) => b.isNotEmpty)
          .toList(growable: false);
    }
    return widget.article.bodyParagraphs
        .map(NewsRepository.sanitizeHtmlToPlainText)
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
  }

  bool get _isShortSnippet {
    final combined = _markdownBlocks.join(' ');
    return _markdownBlocks.length <= 1 || combined.split(RegExp(r'\s+')).length < 45;
  }

  @override
  Widget build(BuildContext context) {
    final article = widget.article;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final catColor = article.category.colorFor(brightness);
    final relatedCircular = MockCircularsData.findById(article.relatedCircularId);
    final isSaved = ref.watch(
      bookmarksProvider.select((s) => s.isArticleSaved(article.id)),
    );
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final hasWebSource =
        article.sourceUrl != null && article.sourceUrl!.startsWith('http');
    final activeProgress =
        _viewMode == _NewsViewMode.web ? _webProgress : _scrollProgress;

    final categoryBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: catColor.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        article.category.label.toUpperCase(),
        style: AppTextStyles.categoryTag(brightness).copyWith(color: catColor),
      ),
    );

    final headlineWidget = Text(
      article.headline,
      style: _adaptiveBodyStyle(
        article.headline,
        brightness,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        height: 1.24,
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          article.source,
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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () {
                AppHaptics.light();
                final added = ref
                    .read(bookmarksProvider.notifier)
                    .toggleArticle(article.id);
                showIosToast(
                  context,
                  message: added ? 'Article bookmarked' : 'Bookmark removed',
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
              onPressed: () => _shareArticle(context),
              child: Icon(
                CupertinoIcons.share,
                size: 20,
                color: AppColors.textPrimary(brightness),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Top reading or WebView loading progress bar
          SizedBox(
            height: 2.5,
            width: double.infinity,
            child: Stack(
              children: [
                ColoredBox(
                  color: AppColors.border(brightness),
                  child: const SizedBox.expand(),
                ),
                AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 160),
                  widthFactor: activeProgress,
                  child: ColoredBox(
                    color: catColor,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),

          if (hasWebSource)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              decoration: BoxDecoration(
                color: AppColors.background(brightness),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.border(brightness),
                    width: 0.5,
                  ),
                ),
              ),
              child: CupertinoSlidingSegmentedControl<_NewsViewMode>(
                groupValue: _viewMode,
                thumbColor: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                backgroundColor: AppColors.neutralFill(brightness),
                onValueChanged: (mode) {
                  if (mode != null) _switchMode(mode);
                },
                children: {
                  _NewsViewMode.reader: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'In-App Reader',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                  _NewsViewMode.web: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'Source WebView',
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                },
              ),
            ),

          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _viewMode == _NewsViewMode.web && _webController != null
                  ? WebViewWidget(
                      key: const ValueKey('webview'),
                      controller: _webController!,
                    )
                  : ListView(
                      key: const ValueKey('reader'),
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding:
                          EdgeInsets.fromLTRB(20, 20, 20, bottomPadding + 36),
                      children: [
                        Row(
                          children: [
                            categoryBadge,
                            const SizedBox(width: 10),
                            Text(
                              '${article.readTimeLabel} · ${article.publishTimeLabel}',
                              style: AppTextStyles.caption(brightness).copyWith(
                                fontWeight: FontWeight.w600,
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
                              child: headlineWidget,
                            ),
                          )
                        else
                          headlineWidget,

                        const SizedBox(height: 10),
                        Text(
                          'By ${article.author} · ${article.source}',
                          style: AppTextStyles.subheadline(brightness).copyWith(
                            color: AppColors.textSecondary(brightness),
                          ),
                        ),
                        if (!NewsRepository.isPlaceholderImageUrl(
                          article.imageUrl,
                        )) ...[
                          const SizedBox(height: 16),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: CachedNetworkImage(
                              imageUrl: article.imageUrl!,
                              width: double.infinity,
                              height: 190,
                              fit: BoxFit.cover,
                              errorWidget: (context, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),

                        if (article.keyTakeaways.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: AppColors.card(brightness),
                              borderRadius: BorderRadius.circular(18),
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
                                      'KEY TAKEAWAYS',
                                      style: AppTextStyles.categoryTag(brightness)
                                          .copyWith(color: catColor),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: catColor.withValues(
                                          alpha: isDark ? 0.22 : 0.10,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        "Banker's Takeaway",
                                        style: AppTextStyles.caption(brightness)
                                            .copyWith(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: catColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                for (final rawPoint in article.keyTakeaways)
                                  Builder(
                                    builder: (context) {
                                      final point = NewsRepository
                                          .sanitizeHtmlToPlainText(rawPoint);
                                      if (point.isEmpty) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 6),
                                              child: Container(
                                                width: 5.5,
                                                height: 5.5,
                                                decoration: BoxDecoration(
                                                  color: catColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Text(
                                                point,
                                                style: _adaptiveBodyStyle(
                                                  point,
                                                  brightness,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  height: 1.42,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        for (final block in _markdownBlocks) ...[
                          _MarkdownParagraph(
                            block: block,
                            styleBuilder: (txt, {double size = 16, FontWeight weight = FontWeight.w400, double height = 1.62}) =>
                                _adaptiveBodyStyle(
                              txt,
                              brightness,
                              fontSize: size,
                              fontWeight: weight,
                              height: height,
                            ),
                            bulletColor: catColor,
                          ),
                          const SizedBox(height: 15),
                        ],

                        if (hasWebSource && _isShortSnippet) ...[
                          BouncingTap(
                            onTap: () => _switchMode(_NewsViewMode.web),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    CupertinoIcons.globe,
                                    size: 18,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Read full source article in-app',
                                      style: AppTextStyles.subheadline(brightness)
                                          .copyWith(
                                        color: accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    CupertinoIcons.chevron_right,
                                    size: 15,
                                    color: accent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],

                        if (relatedCircular != null) ...[
                          const SizedBox(height: 6),
                          _RelatedCircularCard(
                            circular: relatedCircular,
                            onTap: () =>
                                pushCircularDetail(context, relatedCircular),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkdownParagraph extends StatelessWidget {
  const _MarkdownParagraph({
    required this.block,
    required this.styleBuilder,
    required this.bulletColor,
  });

  final String block;
  final TextStyle Function(
    String text, {
    double size,
    FontWeight weight,
    double height,
  }) styleBuilder;
  final Color bulletColor;

  @override
  Widget build(BuildContext context) {
    final trimmed = block.trim();

    if (trimmed.startsWith('### ')) {
      final content = trimmed.substring(4).trim();
      return Text(
        content,
        style: styleBuilder(
          content,
          size: 17,
          weight: FontWeight.w700,
          height: 1.35,
        ),
      );
    }
    if (trimmed.startsWith('## ') || trimmed.startsWith('# ')) {
      final content = trimmed.replaceFirst(RegExp(r'^#{1,2}\s+'), '').trim();
      return Text(
        content,
        style: styleBuilder(
          content,
          size: 19,
          weight: FontWeight.w700,
          height: 1.3,
        ),
      );
    }

    final lines = trimmed.split('\n');
    if (lines.every((l) => l.trimLeft().startsWith('- ') || l.trimLeft().startsWith('• '))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      width: 5.5,
                      height: 5.5,
                      decoration: BoxDecoration(
                        color: bulletColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildRichText(
                      line.trimLeft().substring(2).trim(),
                      styleBuilder(line, size: 15.5, height: 1.56),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return _buildRichText(
      trimmed,
      styleBuilder(trimmed, size: 16, height: 1.62),
    );
  }

  Widget _buildRichText(String text, TextStyle baseStyle) {
    final parts = text.split('**');
    if (parts.length < 3) {
      return Text(text, style: baseStyle);
    }
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          for (int i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd ? baseStyle.copyWith(fontWeight: FontWeight.w700) : null,
            ),
        ],
      ),
    );
  }
}

class _RelatedCircularCard extends StatelessWidget {
  const _RelatedCircularCard({
    required this.circular,
    required this.onTap,
  });

  final CircularModel circular;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final deptColor = circular.department.colorFor(brightness);

    return BouncingTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: deptColor.withValues(alpha: isDark ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: deptColor.withValues(alpha: isDark ? 0.35 : 0.22),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: deptColor.withValues(alpha: isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                CupertinoIcons.doc_text_fill,
                size: 20,
                color: deptColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RELATED CIRCULAR · ${circular.department.code}',
                    style: AppTextStyles.categoryTag(brightness).copyWith(
                      color: deptColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    circular.circularNumber,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    circular.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(brightness).copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: deptColor,
            ),
          ],
        ),
      ),
    );
  }
}
