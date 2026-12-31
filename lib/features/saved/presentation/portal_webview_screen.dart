import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';

/// Opens an official Bangladesh Bank portal cleanly inside an in-app WebView.
Future<void> pushPortalWebView(
  BuildContext context, {
  required String title,
  required String url,
}) {
  AppHaptics.light();
  return Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => PortalWebViewScreen(title: title, url: url),
    ),
  );
}

class PortalWebViewScreen extends StatefulWidget {
  const PortalWebViewScreen({
    super.key,
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  @override
  State<PortalWebViewScreen> createState() => _PortalWebViewScreenState();
}

class _PortalWebViewScreenState extends State<PortalWebViewScreen> {
  WebViewController? _controller;
  double _progress = 0.08;

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.url);
    if (!_isTestBinding && uri != null) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) {
              if (!mounted) return;
              setState(() => _progress = (p / 100.0).clamp(0.0, 1.0));
            },
            onPageFinished: (_) {
              if (!mounted) return;
              setState(() => _progress = 1.0);
            },
          ),
        )
        ..loadRequest(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          widget.title,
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
          onPressed: () {
            AppHaptics.light();
            _controller?.reload();
          },
          child: Icon(
            CupertinoIcons.refresh,
            size: 19,
            color: AppColors.textPrimary(brightness),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_progress < 1.0)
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
                    widthFactor: _progress,
                    child: ColoredBox(
                      color: emerald,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _controller != null
                ? WebViewWidget(controller: _controller!)
                : Center(
                    child: Text(
                      widget.url,
                      style: AppTextStyles.caption(brightness),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
