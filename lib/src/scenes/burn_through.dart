import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/changeover.dart';
import '../core/shading.dart';

/// Burns a scene away like paper to reveal the next.
///
/// Give [child] another key and a hole spreads from [origin]: the old scene
/// browns, chars and glows along its edge, and the new one shows through.
class BurnThrough extends StatefulWidget {
  /// Creates a burning scene.
  const BurnThrough({
    super.key,
    required this.child,
    this.origin = Alignment.center,
    this.emberColor = const Color(0xFFFF7A2B),
    this.duration = const Duration(milliseconds: 2600),
    this.curve = Curves.easeInOutSine,
    this.onSettled,
  });

  /// The scene. A new key starts a change.
  final Widget child;

  /// Where the fire starts.
  final Alignment origin;

  /// Colour of the glowing edge.
  final Color emberColor;

  /// Time until everything is gone.
  final Duration duration;

  /// Easing of the fire. Best kept without overshoot.
  final Curve curve;

  /// Called when the old scene is gone.
  final VoidCallback? onSettled;

  @override
  State<BurnThrough> createState() => _BurnThroughState();
}

class _BurnThroughState extends ChangeoverState<BurnThrough> {
  @override
  void initState() {
    super.initState();
    MotionShaders.precache(const ['burn_through']);
  }

  @override
  Widget childOf(BurnThrough widget) => widget.child;

  @override
  Duration get duration => widget.duration;

  @override
  void ended() => widget.onSettled?.call();

  double _reach(Size size, Offset from) {
    var reach = 1.0;
    for (final corner in [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      size.bottomRight(Offset.zero),
    ]) {
      reach = math.max(reach, (corner - from).distance);
    }
    return reach;
  }

  double get _progress => widget.curve.transform(change.value);

  @override
  Widget wrapLeaving(Widget child) => ShaderEffect(
    name: 'burn_through',
    repaint: change,
    uniforms: (u, size) {
      final from = widget.origin.alongSize(size);
      u
        ..pair(from.dx, from.dy)
        ..number(_progress)
        ..number(change.value * widget.duration.inMilliseconds / 1000)
        ..number(_reach(size, from))
        ..color(widget.emberColor);
    },
    fallback: _paintHole,
    child: child,
  );

  // The arriving child is not touched, but has to sit in the same widget as
  // before when its turn comes to burn.
  @override
  Widget wrapArriving(Widget child) => ShaderEffect(
    name: 'burn_through',
    active: () => false,
    uniforms: (_, _) {},
    fallback: (_, _, _) {},
    child: child,
  );

  /// A glowing round hole, for devices without shaders.
  void _paintHole(Canvas canvas, Size size, ui.Image image) {
    final from = widget.origin.alongSize(size);
    final hole = _progress * 1.1 * _reach(size, from);
    final box = Offset.zero & size;
    canvas.saveLayer(box, Paint());
    paintWhole(canvas, image, box);
    if (hole > 0) {
      canvas
        ..drawCircle(
          from,
          hole,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 18
            ..color = widget.emberColor
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        )
        ..drawCircle(from, hole, Paint()..blendMode = BlendMode.clear);
    }
    canvas.restore();
  }
}
