import 'package:flutter/widgets.dart';

import '../core/motion.dart';

/// Gives any widget a physical press: it sinks, tips toward the finger, and
/// springs back on release.
class SpringPressable extends StatefulWidget {
  /// Creates a pressable surface.
  const SpringPressable({
    super.key,
    required this.child,
    required this.onPressed,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.tilt = 0.12,
    this.spring,
    this.semanticLabel,
  });

  /// The surface.
  final Widget child;

  /// Called on tap. Null disables the effect.
  final VoidCallback? onPressed;

  /// Called on long press.
  final VoidCallback? onLongPress;

  /// Scale while held.
  final double pressedScale;

  /// Maximum tilt in radians toward the touch point. Zero for none.
  final double tilt;

  /// Release spring. Defaults to [MotionSprings.bouncy].
  final SpringDescription? spring;

  /// Accessibility label. Defaults to the child's semantics.
  final String? semanticLabel;

  @override
  State<SpringPressable> createState() => _SpringPressableState();
}

class _SpringPressableState extends State<SpringPressable> {
  bool _down = false;
  Offset _lean = Offset.zero;

  void _press(TapDownDetails details) {
    final size = context.size ?? Size.zero;
    setState(() {
      _down = true;
      _lean = size.isEmpty
          ? Offset.zero
          : Offset(
              (details.localPosition.dx / size.width * 2 - 1).clamp(-1, 1),
              (details.localPosition.dy / size.height * 2 - 1).clamp(-1, 1),
            );
    });
  }

  void _release() => setState(() {
    _down = false;
    _lean = Offset.zero;
  });

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final spring = _down
        ? MotionSprings.snappy
        : widget.spring ?? MotionSprings.bouncy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? _press : null,
        onTapUp: enabled ? (_) => _release() : null,
        onTapCancel: enabled ? _release : null,
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        child: SpringBuilder(
          value: _down ? 1 : 0,
          spring: spring,
          child: widget.child,
          builder: (context, press, child) => SpringOffsetBuilder(
            value: _lean,
            spring: spring,
            child: child,
            builder: (context, lean, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateX(-lean.dy * widget.tilt)
                ..rotateY(lean.dx * widget.tilt)
                ..scaleByDouble(
                  1 - (1 - widget.pressedScale) * press,
                  1 - (1 - widget.pressedScale) * press,
                  1,
                  1,
                ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
