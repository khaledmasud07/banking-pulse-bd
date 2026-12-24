import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/circulars/models/circular_model.dart';
import '../../features/pdf_viewer/presentation/pdf_viewer_screen.dart';
import '../../features/saved/providers/offline_cache_provider.dart';
import '../utils/haptics.dart';
import '../widgets/ios_toast.dart';

/// Opens Bangladesh Bank circular PDFs via the native system PDF viewer
/// (e.g. Google Drive PDF Viewer on Android) when cached locally, or via
/// Google Drive Viewer / external browser when streaming online.
abstract final class PdfLauncherService {
  static Uri buildGoogleDriveViewerUri(String rawPdfUrl) {
    final encoded = Uri.encodeComponent(rawPdfUrl);
    return Uri.parse(
      'https://drive.google.com/viewerng/viewer?embedded=true&url=$encoded',
    );
  }

  static Future<void> openCircularPdf(
    BuildContext context,
    WidgetRef ref,
    CircularModel circular,
  ) async {
    AppHaptics.light();

    // 1. Prefer cached local PDF opened directly in Google Drive PDF Viewer / native viewer.
    final cached = ref.read(offlineCacheProvider).entryFor(circular.id);
    if (cached != null) {
      final file = File(cached.localFilePath);
      if (await file.exists()) {
        final result = await OpenFilex.open(
          file.path,
          type: 'application/pdf',
        );
        if (result.type == ResultType.done) return;
        if (context.mounted) {
          showIosToast(
            context,
            message: 'Opening in built-in viewer',
            icon: CupertinoIcons.doc_richtext,
          );
          await pushPdfViewer(context, circular);
        }
        return;
      }
    }

    // 2. If a remote URL exists, stream via Google Drive Viewer (external app mode).
    final remoteUrl = circular.pdfUrl?.trim();
    if (remoteUrl != null && remoteUrl.startsWith('http')) {
      final viewerUri = buildGoogleDriveViewerUri(remoteUrl);
      final opened = await launchUrl(
        viewerUri,
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;

      // Fallback directly to raw PDF URL in external viewer/browser.
      final rawOpened = await launchUrl(
        Uri.parse(remoteUrl),
        mode: LaunchMode.externalApplication,
      );
      if (rawOpened) return;
    }

    // 3. Offline mock fallback: cache bundled asset and open natively (or built-in viewer).
    final saved =
        await ref.read(offlineCacheProvider.notifier).cacheCircular(circular);
    if (saved != null) {
      final result = await OpenFilex.open(
        saved.localFilePath,
        type: 'application/pdf',
      );
      if (result.type == ResultType.done) return;
    }

    if (context.mounted) {
      await pushPdfViewer(context, circular);
    }
  }
}
