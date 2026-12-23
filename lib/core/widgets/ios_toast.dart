import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'glass_container.dart';

OverlayEntry? _activeToast;
Timer? _toastTimer;

/// Shows a subtle iOS-style floating frosted glass toast banner.
void showIosToast(
  BuildContext context, {
  required String message,
  IconData icon = CupertinoIcons.checkmark_circle_fill,
}) {
  _toastTimer?.cancel();
  _activeToast?.remove();
  _activeToast = null;

  final overlay = Overlay.of(context);
  final brightness = Theme.of(context).brightness;
  final isDark = brightness == Brightness.dark;
  final topPadding = MediaQuery.paddingOf(context).top;

  final entry = OverlayEntry(
    builder: (_) => Positioned(
      top: topPadding + 10,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: Material(
          color: Colors.transparent,
          child: Center(
            child: GlassContainer(
              borderRadius: BorderRadius.circular(999),
              blurSigma: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              backgroundColor: isDark
                  ? const Color(0xE62C2C2E)
                  : const Color(0xE6FFFFFF),
              borderColor: AppColors.border(brightness),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: AppColors.brandEmerald(brightness),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.subheadline(brightness).copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  _activeToast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2100), () {
    entry.remove();
    if (_activeToast == entry) _activeToast = null;
  });
}
