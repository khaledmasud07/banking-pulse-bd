import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/glass_container.dart';

/// Sleek TV-style frosted-glass breaking-news marquee at the top of Dashboard.
/// Gently pauses on press-and-hold and resumes automatically on release.
class AiTickerBar extends StatefulWidget {
  const AiTickerBar({
    super.key,
    required this.items,
  });

  final List<String> items;

  @override
  State<AiTickerBar> createState() => _AiTickerBarState();
}

class _AiTickerBarState extends State<AiTickerBar>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _trackKey = GlobalKey();
  Ticker? _ticker;
  Duration? _lastElapsed;
  double _offset = 0;
  bool _isPaused = false;

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    if (!_isTestBinding) {
      _ticker = createTicker(_onTick)..start();
    }
  }

  @override
  void didUpdateWidget(covariant AiTickerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items) {
      _offset = 0;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _isPaused || !_scrollController.hasClients) {
      _lastElapsed = elapsed;
      return;
    }
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;

    final dtSeconds = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dtSeconds <= 0 || dtSeconds > 0.25) return;

    final box = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    final singleWidth = box?.size.width ?? 0;
    if (singleWidth <= 0) return;

    _offset += dtSeconds * 42.0; // smooth ~42 px/s continuous 60fps scroll
    if (_offset >= singleWidth) {
      _offset -= singleWidth;
    }
    _scrollController.jumpTo(_offset);
  }

  void _setPaused(bool paused) {
    if (_isPaused == paused) return;
    setState(() => _isPaused = paused);
    if (paused) {
      AppHaptics.light();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => _setPaused(true),
      onLongPressEnd: (_) => _setPaused(false),
      onTapDown: (_) => _setPaused(true),
      onTapUp: (_) => _setPaused(false),
      onTapCancel: () => _setPaused(false),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(14),
        blurSigma: 22,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        backgroundColor: isDark
            ? const Color(0xCC121417)
            : const Color(0xEBFFFFFF),
        borderColor: isDark
            ? accent.withValues(alpha: 0.30)
            : AppColors.border(brightness),
        shadows: [
          BoxShadow(
            color: (isDark ? accent : Colors.black)
                .withValues(alpha: isDark ? 0.14 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
            spreadRadius: -4,
          ),
        ],
        child: Row(
          children: [
            // Left anchor badge: AI PULSE + subtle dot
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: emerald.withValues(alpha: isDark ? 0.45 : 0.25),
                  width: 0.8,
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
                      fontSize: 9.5,
                      letterSpacing: 0.7,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : emerald,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ClipRect(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TickerTrack(
                        key: _trackKey,
                        items: widget.items,
                        accent: accent,
                        emerald: emerald,
                        brightness: brightness,
                      ),
                      _TickerTrack(
                        items: widget.items,
                        accent: accent,
                        emerald: emerald,
                        brightness: brightness,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TickerTrack extends StatelessWidget {
  const _TickerTrack({
    super.key,
    required this.items,
    required this.accent,
    required this.emerald,
    required this.brightness,
  });

  final List<String> items;
  final Color accent;
  final Color emerald;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final baseStyle = AppTextStyles.caption(brightness).copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.textPrimary(brightness),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final spans = <InlineSpan>[];
    for (final item in items) {
      spans.addAll(_buildHighlightedItem(item, baseStyle));
      spans.add(
        TextSpan(
          text: '   •   ',
          style: baseStyle.copyWith(
            color: AppColors.textTertiary(brightness),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      softWrap: false,
    );
  }

  List<InlineSpan> _buildHighlightedItem(String item, TextStyle baseStyle) {
    final dashIdx = item.indexOf('—');
    if (dashIdx > 0) {
      final lead = item.substring(0, dashIdx).trim();
      final rest = item.substring(dashIdx + 1).trim();
      return [
        TextSpan(
          text: lead,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
        TextSpan(text: ' — ', style: baseStyle),
        ..._highlightNumbers(rest, baseStyle),
      ];
    }
    return _highlightNumbers(item, baseStyle);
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
