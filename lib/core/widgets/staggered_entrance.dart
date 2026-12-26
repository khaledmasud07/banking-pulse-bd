import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Staggered iOS fade and 12px upward slide entrance for initially visible cards.
/// Automatically skips entrance animation when [animate] is false (e.g. off-screen
/// recycled items during fast scrolling) so 60-120fps scrolling never stutters.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.duration = const Duration(milliseconds: 360),
    this.animate = true,
  });

  final int index;
  final Widget child;
  final Duration duration;
  final bool animate;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    final shouldAnimate = widget.animate && widget.index < 8;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: shouldAnimate ? 0.0 : 1.0,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
    );

    if (shouldAnimate) {
      final delayMs = (widget.index * 36).clamp(0, 240);
      if (delayMs == 0) {
        _controller.forward();
      } else {
        _delayTimer = Timer(Duration(milliseconds: delayMs), () {
          if (mounted) _controller.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || widget.index >= 8) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final v = _curved.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 12.0 * (1.0 - v)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
