import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/haptics.dart';

/// Spring-physics iOS press scale wrapper (`0.96`) with light haptic feedback.
class BouncingTap extends StatefulWidget {
  const BouncingTap({
    super.key,
    required this.child,
    required this.onTap,
    this.scaleDown = 0.96,
    this.enableHaptic = true,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final bool enableHaptic;
  final BorderRadius? borderRadius;

  @override
  State<BouncingTap> createState() => _BouncingTapState();
}

class _BouncingTapState extends State<BouncingTap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isPressed = false;

  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 24.0,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateToPressed() {
    if (_isPressed) return;
    _isPressed = true;
    _controller.animateTo(
      widget.scaleDown,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutExpo,
    );
  }

  void _springRelease() {
    if (!_isPressed) return;
    _isPressed = false;
    final sim = SpringSimulation(_releaseSpring, _controller.value, 1.0, 0.0);
    _controller.animateWith(sim);
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    if (widget.enableHaptic) {
      AppHaptics.light();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _animateToPressed(),
      onTapUp: widget.onTap == null ? null : (_) => _springRelease(),
      onTapCancel: _springRelease,
      onTap: _handleTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.scale(
            scale: _controller.value,
            alignment: Alignment.center,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
