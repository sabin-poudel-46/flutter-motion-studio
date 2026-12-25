import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Looks at its child through a tube of mirrors.
///
/// It turns slowly by itself. Drag to turn it yourself and to move over the
/// picture. Any child will do; busy, colourful ones work best.
class Kaleidoscope extends StatefulWidget {
  /// Creates a kaleidoscope over an opaque [child].
  const Kaleidoscope({
    super.key,
    required this.child,
    this.sides = 6,
    this.speed = 1,
    this.zoom = 1.4,
    this.facets = 0.6,
    this.live = false,
  });

  /// The picture at the end of the tube.
  final Widget child;

  /// Number of mirrored pairs round the middle.
  final int sides;

  /// Turning speed. Zero only answers to the finger.
  final double speed;

  /// Magnification of the picture.
  final double zoom;

  /// How visible the mirrors are, from 0 to 1.
  final double facets;

  /// Set to true when [child] moves. A still child is captured once.
  final bool live;

  @override
  State<Kaleidoscope> createState() => _KaleidoscopeState();
}

class _KaleidoscopeState extends State<Kaleidoscope>
    with MotionTickers, SceneClock {
  double _turn = 0.4, _rate = 0;
  Offset _look = const Offset(0.5, 0.5), _drift = Offset.zero;
  bool _held = false;

  @override
  bool get awake =>
      widget.speed > 0 ||
      widget.live ||
      _held ||
      _rate.abs() > 0.01 ||
      _drift.distance > 0.002;

  @override
  void didUpdateWidget(Kaleidoscope oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) {
    if (_held) return;
    _turn += (_rate + 0.24 * widget.speed) * dt;
    _look +=
        _drift * dt +
        Offset(math.cos(time * 0.31), math.sin(time * 0.23)) *
            (0.035 * widget.speed * dt);
    final slow = math.exp(-dt * 1.8);
    _rate *= slow;
    _drift *= slow;
  }

  void _drag(DragUpdateDetails d) {
    _turn += d.delta.dx * 0.007;
    _look += Offset(d.delta.dx * 0.0007, d.delta.dy * 0.0024);
    wake();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onPanStart: (_) => _held = true,
    onPanUpdate: _drag,
    onPanEnd: (d) {
      final v = d.velocity.pixelsPerSecond;
      _held = false;
      _rate = (v.dx * 0.007).clamp(-7.0, 7.0);
      _drift = Offset(0, (v.dy * 0.0012).clamp(-1.2, 1.2));
      wake();
    },
    onPanCancel: () => _held = false,
    child: ShaderEffect(
      name: 'kaleidoscope',
      repaint: frame,
      live: widget.live,
      uniforms: (u, size) => u
        ..number(math.max(2, widget.sides).toDouble())
        ..number(_turn)
        ..pair(_look.dx, _look.dy)
        ..number(math.max(0.2, widget.zoom))
        ..number(widget.facets),
      fallback: _paintWedges,
      child: widget.child,
    ),
  );

  /// Mirrored wedges cut from the picture, for devices without shaders.
  void _paintWedges(Canvas canvas, Size size, ui.Image image) {
    final sides = math.max(2, widget.sides);
    final wedge = math.pi / sides;
    final far = size.longestSide;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-_turn * 0.35);
    for (var i = 0; i < sides * 2; i++) {
      canvas
        ..save()
        ..rotate(wedge * (i.isEven ? i : i + 1));
      if (i.isOdd) canvas.scale(1, -1);
      canvas
        ..clipPath(
          Path()..addPolygon([
            Offset.zero,
            Offset(far, -0.6),
            Offset(far, far * math.tan(math.min(wedge, 1.5)) + 0.6),
          ], true),
        )
        ..rotate(_turn);
      paintWhole(
        canvas,
        image,
        Rect.fromCircle(center: Offset.zero, radius: far * 1.1),
      );
      canvas.restore();
    }
  }
}
