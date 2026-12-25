import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Stamping of a [HoloFoil].
enum FoilPattern {
  /// Fine slanted lines.
  lines,

  /// Overlapping fish scales.
  scales,

  /// Rays from the middle.
  rays,
}

/// Turns its child into a holographic card.
///
/// Drag across it: the card leans, bands of colour sweep over the foil and
/// single grains flash. Left alone it sways a little, like a card in a hand.
class HoloFoil extends StatefulWidget {
  /// Creates foil over [child].
  const HoloFoil({
    super.key,
    required this.child,
    this.pattern = FoilPattern.lines,
    this.intensity = 0.8,
    this.grain = 9,
    this.radius = 18,
    this.lean = 0.3,
    this.sway = 1,
  });

  /// The card. Dark and saturated colours show the foil best.
  final Widget child;

  /// How the foil is stamped.
  final FoilPattern pattern;

  /// Strength of the foil, from 0 to 1.
  final double intensity;

  /// Size of the stamping in logical pixels.
  final double grain;

  /// Corner radius of [child].
  final double radius;

  /// Furthest lean, in radians.
  final double lean;

  /// Movement when left alone. Zero lets it rest.
  final double sway;

  @override
  State<HoloFoil> createState() => _HoloFoilState();
}

class _HoloFoilState extends State<HoloFoil> with MotionTickers, SceneClock {
  Offset _lean = Offset.zero, _speed = Offset.zero;
  Offset? _held;
  double _idle = 1;

  @override
  bool get awake =>
      widget.sway > 0 ||
      _held != null ||
      _lean.distance > 0.002 ||
      _speed.distance > 0.01;

  @override
  void didUpdateWidget(HoloFoil oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) {
    _idle += ((_held == null ? 1 : 0) - _idle) * math.min(1, dt * 1.6);
    final goal =
        _held ??
        Offset(math.sin(time * 0.9), math.sin(time * 0.67 + 1)) *
            (0.42 * widget.sway * _idle);
    _speed += ((goal - _lean) * 90 - _speed * 13) * dt;
    _lean += _speed * dt;
  }

  @override
  void settle() {
    _lean = _held ?? const Offset(-0.2, 0.15);
    _speed = Offset.zero;
  }

  void _touch(Offset? at) {
    if (!mounted) return;
    final size = context.size;
    if (at == null || size == null || size.isEmpty) {
      _held = null;
    } else {
      final p = Offset(at.dx / size.width * 2 - 1, at.dy / size.height * 2 - 1);
      _held = Offset(p.dx.clamp(-1.0, 1.0), p.dy.clamp(-1.0, 1.0));
    }
    wake();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _touch(e.localPosition),
    onPointerMove: (e) => _touch(e.localPosition),
    onPointerUp: (_) => _touch(null),
    onPointerCancel: (_) => _touch(null),
    child: AnimatedBuilder(
      animation: frame,
      builder: (context, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(-_lean.dy * widget.lean)
          ..rotateY(_lean.dx * widget.lean),
        child: child,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: ShaderCanvas(
                name: 'holo_foil',
                repaint: frame,
                uniforms: (u, size) => u
                  ..pair(_lean.dx, _lean.dy)
                  ..number(widget.intensity)
                  ..number(widget.pattern.index.toDouble())
                  ..number(math.max(2, widget.grain))
                  ..number(widget.radius),
                fallback: _paintSheen,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// A band of plain rainbow, for devices without shaders.
  void _paintSheen(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(widget.radius)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-1.6 + _lean.dx, -1.4 + _lean.dy),
          end: Alignment(1.6 + _lean.dx, 1.4 + _lean.dy),
          colors: [
            for (final c in const [
              Color(0x00FFFFFF),
              Color(0xFFFF8FA3),
              Color(0xFFFFE08A),
              Color(0xFF8DF0C0),
              Color(0xFF8AB6FF),
              Color(0x00FFFFFF),
            ])
              c.withValues(alpha: c.a * 0.4 * widget.intensity.clamp(0, 1)),
          ],
        ).createShader(box),
    );
  }
}
