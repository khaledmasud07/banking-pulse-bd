import 'dart:io';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Copies the currently installed APK to `cacheDir` via Android native channel
/// and shares it via `share_plus` alongside an intro message.
abstract final class ApkShareHelper {
  static const MethodChannel _channel = MethodChannel(
    'com.bankingpulse.banking_pulse_bd/apk_share',
  );

  static const String defaultShareMessage =
      'BB Pulse — Bangladesh Bank circulars (2010–2026), Bangla/English AI summaries, offline PDF reader, banking news & macro indicators.\nInstall the attached APK or visit https://www.bb.org.bd';

  /// Prepares the cached APK path on Android, returning `null` on unsupported
  /// platforms or in unit/widget test environments.
  static Future<String?> prepareInstalledApkPath() async {
    try {
      final path = await _channel.invokeMethod<String>('prepareApkForShare');
      if (path == null || path.trim().isEmpty) return null;
      final file = File(path);
      if (!await file.exists() || await file.length() == 0) return null;
      return path;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Shares the actual APK file when available, falling back cleanly to text
  /// share or clipboard copy.
  static Future<bool> shareAppApk() async {
    final apkPath = await prepareInstalledApkPath();
    try {
      if (apkPath != null) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile(
                apkPath,
                mimeType: 'application/vnd.android.package-archive',
              ),
            ],
            text: defaultShareMessage,
            subject: 'BB Pulse — Official App APK',
          ),
        );
        return true;
      }

      await SharePlus.instance.share(
        ShareParams(
          text: defaultShareMessage,
          subject: 'BB Pulse — Bangladesh Bank Intelligence App',
        ),
      );
      return true;
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: defaultShareMessage));
      return false;
    }
  }
}
