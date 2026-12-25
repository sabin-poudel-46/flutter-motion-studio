import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Drops of liquid metal that merge, stretch and pull apart.
///
/// They circle each other slowly. Hold a finger down and they gather under it;
/// let go and they part again.
class LiquidMetal extends StatefulWidget {
  /// Creates a pool of metal that fills its box.
  const LiquidMetal({
    super.key,
    this.count = 6,
    this.size = 0.13,
    this.tint = const Color(0xFFFFFFFF),
    this.skyColor = const Color(0xFFE9EBEE),
    this.floorColor = const Color(0xFFC9B8A6),
    this.speed = 1,
    this.pull = 1,
    this.child,
  });

  /// Number of drops, up to eight.
  final int count;

  /// Radius of a middling drop as a fraction of the shorter side.
  final double size;

  /// Colour of the metal. White is chrome; try a warm yellow for gold.
  final Color tint;

  /// Colour at the top of the room, also seen in the reflections.
  final Color skyColor;

  /// Colour at the bottom of the room, also seen in the reflections.
  final Color floorColor;

  /// Speed of the drift.
  final double speed;

  /// How eagerly drops come to a finger.
  final double pull;

  /// Content over the metal.
  final Widget? child;

  @override
  State<LiquidMetal> createState() => _LiquidMetalState();
}

class _LiquidMetalState extends State<LiquidMetal>
    with MotionTickers, SceneClock {
  static const _most = 8;
  final List<double> _x = List.filled(_most, 0), _y = List.filled(_most, 0);
  final List<double> _vx = List.filled(_most, 0), _vy = List.filled(_most, 0);
  Size _size = Size.zero;
  Offset? _finger;
  double _drift = 1.4;

  int get _n => widget.count.clamp(1, _most);

  double _radius(int i) =>
      widget.size *
      _size.shortestSide *
      const [1.3, 0.8, 1.05, 0.62, 0.9, 0.7, 0.5, 0.75][i];

  Offset _home(int i) {
    final a = i * 2.39996 + _drift * (0.34 + 0.05 * (i % 3));
    final r = 0.12 + 0.3 * math.sqrt((i + 0.4) / _n);
    // Slow breathing brings neighbours together and apart.
    final breathe = 1 + 0.32 * math.sin(_drift * 0.62 + i * 1.9);
    return _size.center(Offset.zero) +
        Offset(math.cos(a) * 0.92, math.sin(a)) *
            (r * breathe * _size.shortestSide);
  }

  void _layOut(Size size) {
    if (size == _size) return;
    _size = size;
    for (var i = 0; i < _most; i++) {
      final h = _home(i);
      _x[i] = h.dx;
      _y[i] = h.dy;
      _vx[i] = _vy[i] = 0;
    }
  }

  @override
  void advance(double dt) {
    _drift += dt * widget.speed;
    final finger = _finger;
    for (var i = 0; i < _n; i++) {
      final home = _home(i);
      var goal = home;
      var stiffness = 16.0;
      if (finger != null) {
        // Each keeps its own side, so the drops crowd instead of coinciding.
        final side = home - _size.center(Offset.zero);
        goal = finger + side * 0.46;
        stiffness = 26 * widget.pull * (1.25 - 0.09 * i);
      }
      _vx[i] += ((goal.dx - _x[i]) * stiffness - _vx[i] * 6.2) * dt;
      _vy[i] += ((goal.dy - _y[i]) * stiffness - _vy[i] * 6.2) * dt;
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
    }
  }

  void _hold(Offset? at) {
    _finger = at;
    wake();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _layOut(box.biggest);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _hold(e.localPosition),
        onPointerMove: (e) => _finger = e.localPosition,
        onPointerUp: (_) => _hold(null),
        onPointerCancel: (_) => _hold(null),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ShaderCanvas(
              name: 'liquid_metal',
              repaint: frame,
              uniforms: (u, size) {
                u
                  ..number(1 / MediaQuery.devicePixelRatioOf(context))
                  ..color(widget.tint)
                  ..color(widget.skyColor)
                  ..color(widget.floorColor);
                for (var i = 0; i < _most; i++) {
                  u
                    ..pair(_x[i], _y[i])
                    ..pair(i < _n ? _radius(i) : 0, 0);
                }
              },
              fallback: _paintBeads,
            ),
            ?widget.child,
          ],
        ),
      );
    },
  );

  /// Separate shaded beads, for devices without shaders.
  void _paintBeads(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [widget.skyColor, widget.floorColor],
        ).createShader(box),
    );
    for (var i = 0; i < _n; i++) {
      final ball = Rect.fromCircle(
        center: Offset(_x[i], _y[i]),
        radius: _radius(i),
      );
      canvas.drawOval(
        ball,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.45, 0.55, 1],
            colors: [
              const Color(0xFFFFFFFF),
              Color.lerp(widget.tint, const Color(0xFF8B9099), 0.5)!,
              const Color(0xFF34363C),
              widget.floorColor,
            ],
          ).createShader(ball),
      );
    }
  }
}
