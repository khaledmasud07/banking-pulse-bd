import 'package:flutter/services.dart';

/// Opens native `mailto:` composer strictly without allowing external web URLs.
abstract final class MailtoLauncher {
  static const MethodChannel _channel = MethodChannel(
    'com.bankingpulse.banking_pulse_bd/mailto',
  );

  static const String feedbackEmail = 'khaled.masud.bb@gmail.com';
  static const String defaultSubject =
      'BB Pulse App — Suggestion / Complaint';

  /// Builds a RFC-compatible `mailto:` URI using `%20` for spaces.
  static Uri buildFeedbackUri({required String message}) {
    final cleanMessage = message.trim();
    final encodedSubject = Uri.encodeComponent(defaultSubject);
    final encodedBody = Uri.encodeComponent(cleanMessage);
    return Uri.parse(
      'mailto:$feedbackEmail?subject=$encodedSubject&body=$encodedBody',
    );
  }

  /// Launches the platform email composer with the feedback payload.
  /// Returns `false` if no mail client handled it (e.g. desktop test runner).
  static Future<bool> launchFeedbackEmail({required String message}) async {
    final uri = buildFeedbackUri(message: message);
    try {
      final launched = await _channel.invokeMethod<bool>(
        'openMailto',
        {'url': uri.toString()},
      );
      return launched ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
