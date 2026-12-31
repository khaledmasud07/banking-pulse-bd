import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/glass_container.dart';

/// Sleek 2-line frosted-glass AI Pulse card at the top of the Dashboard.
/// Auto-cycles highlights with smooth fade/slide transitions; tap cycles next,
/// press-and-hold pauses reading.
class AiTickerBar extends StatefulWidget {
  const AiTickerBar({
    super.key,
    required this.items,
  });

  final List<String> items;

  @override
  State<AiTickerBar> createState() => _AiTickerBarState();
}

class _AiTickerBarState extends State<AiTickerBar> {
  Timer? _cycleTimer;
  int _activeIndex = 0;
  bool _isPaused = false;

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    if (!_isTestBinding) {
      _cycleTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _advance(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant AiTickerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items) {
      _activeIndex = 0;
    }
  }

  void _advance() {
    if (!mounted || _isPaused || widget.items.length <= 1) return;
    setState(() {
      _activeIndex = (_activeIndex + 1) % widget.items.length;
    });
  }

  void _cycleManually() {
    if (widget.items.length <= 1) return;
    AppHaptics.light();
    setState(() {
      _activeIndex = (_activeIndex + 1) % widget.items.length;
    });
  }

  void _setPaused(bool paused) {
    if (_isPaused == paused) return;
    setState(() => _isPaused = paused);
    if (paused) AppHaptics.light();
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final index = _activeIndex % widget.items.length;
    final currentText = widget.items[index];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _cycleManually,
      onLongPressStart: (_) => _setPaused(true),
      onLongPressEnd: (_) => _setPaused(false),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(16),
        blurSigma: 22,
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        backgroundColor: isDark
            ? const Color(0xCC121417)
            : const Color(0xEBFFFFFF),
        borderColor: isDark
            ? accent.withValues(alpha: 0.24)
            : AppColors.border(brightness),
        shadows: [
          BoxShadow(
            color: (isDark ? accent : Colors.black)
                .withValues(alpha: isDark ? 0.12 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
            spreadRadius: -4,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [
                              emerald.withValues(alpha: 0.30),
                              accent.withValues(alpha: 0.28),
                            ]
                          : [
                              emerald.withValues(alpha: 0.14),
                              accent.withValues(alpha: 0.14),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: emerald.withValues(alpha: isDark ? 0.40 : 0.22),
                      width: 0.7,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TickerLiveDot(
                        color: _isPaused ? AppColors.systemOrangeLight : emerald,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'AI PULSE',
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          fontSize: 9.2,
                          letterSpacing: 0.7,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : emerald,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '${index + 1}/${widget.items.length}',
                  style: AppTextStyles.caption(brightness).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary(brightness),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 11,
                  color: AppColors.textTertiary(brightness),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: SizedBox(
                key: ValueKey('ticker_$index'),
                width: double.infinity,
                child: _TwoLineHeadline(
                  item: currentText,
                  accent: accent,
                  emerald: emerald,
                  brightness: brightness,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TwoLineHeadline extends StatelessWidget {
  const _TwoLineHeadline({
    required this.item,
    required this.accent,
    required this.emerald,
    required this.brightness,
  });

  final String item;
  final Color accent;
  final Color emerald;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final baseStyle = AppTextStyles.caption(brightness).copyWith(
      fontSize: 12.2,
      height: 1.32,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary(brightness),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final dashIdx = item.indexOf('—');
    final spans = <InlineSpan>[];
    if (dashIdx > 0) {
      final lead = item.substring(0, dashIdx).trim();
      final rest = item.substring(dashIdx + 1).trim();
      spans.addAll([
        TextSpan(
          text: lead,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
        TextSpan(text: ' — ', style: baseStyle),
        ..._highlightNumbers(rest, baseStyle),
      ]);
    } else {
      spans.addAll(_highlightNumbers(item, baseStyle));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  List<InlineSpan> _highlightNumbers(String text, TextStyle baseStyle) {
    final pattern = RegExp(
      r'(?:[\$৳]?\d+(?:\.\d+)?(?:%|B|M|K| Cr)?|\b(?:BRPD|FEID|DOS|DFIM|PSD|SMESPD|ACD|ACTIVE|HOLDS|NEW|REVISED|DUE)\b)',
    );
    final matches = pattern.allMatches(text);
    if (matches.isEmpty) return [TextSpan(text: text, style: baseStyle)];

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(
          TextSpan(text: text.substring(cursor, m.start), style: baseStyle),
        );
      }
      spans.add(
        TextSpan(
          text: m.group(0),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: emerald,
          ),
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
    }
    return spans;
  }
}

class _TickerLiveDot extends StatefulWidget {
  const _TickerLiveDot({required this.color});

  final Color color;

  @override
  State<_TickerLiveDot> createState() => _TickerLiveDotState();
}

class _TickerLiveDotState extends State<_TickerLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    final isTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: 6.5,
          height: 6.5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 + 0.35 * t),
                blurRadius: 4 + 4 * t,
              ),
            ],
          ),
        );
      },
    );
  }
}
