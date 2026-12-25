import 'dart:math' as math;
import 'dart:ui' show Tangent;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Shapes a [Flourish] can take.
enum FlourishStyle {
  /// Two scrolls that curl back on themselves.
  scroll,

  /// Waves that grow smaller towards the ends.
  wave,

  /// A stem with leaves.
  vine,
}

/// An ornament for the end of a chapter, drawn from the middle outwards with a
/// broad pen.
class Flourish extends StatelessWidget {
  /// Creates an ornament.
  const Flourish({
    super.key,
    required this.visible,
    this.style = FlourishStyle.scroll,
    this.color,
    this.size = const Size(240, 56),
    this.nib = 4.5,
    this.duration = const Duration(milliseconds: 1400),
    this.onDrawn,
  });

  /// Whether the ornament is drawn.
  final bool visible;

  /// Shape.
  final FlourishStyle style;

  /// Ink colour.
  final Color? color;

  /// Size of the ornament.
  final Size size;

  /// Width of the pen at its broadest.
  final double nib;

  /// Time to draw it. Taking it back is quicker.
  final Duration duration;

  /// Called when the last stroke is done.
  final VoidCallback? onDrawn;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: visible ? 1 : 0),
      duration: Motion.duration(context, visible ? duration : duration * 0.4),
      onEnd: () {
        if (visible) Motion.report(onDrawn);
      },
      builder: (context, t, _) => CustomPaint(
        size: size,
        painter: _FlourishPainter(
          t,
          style,
          color ?? Theme.of(context).colorScheme.onSurface,
          nib,
        ),
      ),
    ),
  );
}

class _FlourishPainter extends CustomPainter {
  _FlourishPainter(this.t, this.style, this.color, this.nib);
  final double t;
  final FlourishStyle style;
  final Color color;
  final double nib;

  /// Right half in a box that is 1 high on either side of the line.
  Path _stem(double w, double h) {
    final p = Path()..moveTo(w * 0.09, 0);
    switch (style) {
      case FlourishStyle.scroll:
        p
          ..cubicTo(w * 0.26, -h * 1.05, w * 0.42, -h * 0.55, w * 0.52, h * 0.1)
          ..cubicTo(w * 0.62, h * 0.78, w * 0.9, h * 0.95, w * 0.97, h * 0.2)
          ..cubicTo(w * 1.0, -h * 0.5, w * 0.8, -h * 0.72, w * 0.755, -h * 0.12)
          ..cubicTo(w * 0.74, h * 0.3, w * 0.86, h * 0.36, w * 0.88, h * 0.06);
      case FlourishStyle.wave:
        var x = 0.09;
        var up = true;
        for (final (wide, high) in const [
          (0.28, 0.95),
          (0.22, 0.72),
          (0.17, 0.5),
          (0.12, 0.3),
          (0.09, 0.14),
        ]) {
          final to = x + wide;
          final y = (up ? -1 : 1) * h * high * 1.2;
          p.cubicTo(
            w * (x + wide * 0.35),
            y,
            w * (to - wide * 0.35),
            y,
            w * to,
            0,
          );
          x = to;
          up = !up;
        }
      case FlourishStyle.vine:
        p
          ..cubicTo(w * 0.3, h * 0.5, w * 0.42, -h * 0.6, w * 0.64, -h * 0.1)
          ..cubicTo(w * 0.78, h * 0.22, w * 0.88, h * 0.1, w * 0.98, -h * 0.4);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = size.width / 2;
    final h = size.height / 2 - nib / 2;
    canvas.translate(w, size.height / 2);
    final fill = Paint()..color = color;
    final gem = Curves.easeOutBack.transform((t / 0.22).clamp(0, 1));
    final g = size.height * 0.13 * gem;
    canvas.drawPath(
      Path()..addPolygon([
        Offset(0, -g * 1.25),
        Offset(g * 0.85, 0),
        Offset(0, g * 1.25),
        Offset(-g * 0.85, 0),
      ], true),
      fill,
    );
    final drawn = Curves.easeInOutSine.transform(((t - 0.1) / 0.9).clamp(0, 1));
    if (drawn <= 0) return;
    final shape = Path();
    for (final m in _stem(w, h).computeMetrics()) {
      final n = math.max(2, (m.length / 2.5).round());
      final last = (n * drawn).ceil();
      final left = <Offset>[];
      final right = <Offset>[];
      for (var i = 0; i <= last; i++) {
        final at = math.min(i / n, drawn);
        final tan = m.getTangentForOffset(m.length * at);
        if (tan == null) continue;
        // Swells in the middle of the stroke and thins to a hair at both ends.
        final body = math.pow(math.sin(math.pi * (0.06 + 0.9 * at)), 0.8);
        // A broad pen is thicker going down than going across.
        final slant = 0.55 + 0.45 * tan.vector.dy.abs();
        final half = 0.35 + nib / 2 * body * slant;
        final side = Offset(-tan.vector.dy, tan.vector.dx) * half;
        left.add(tan.position + side);
        right.add(tan.position - side);
      }
      if (left.length < 2) continue;
      shape.addPolygon([...left, ...right.reversed], true);
      if (style == FlourishStyle.vine) {
        _leaves(shape, m.length, m.getTangentForOffset, drawn, h);
      }
    }
    for (final s in [1.0, -1.0]) {
      canvas
        ..save()
        ..scale(s, 1)
        ..drawPath(shape, fill)
        ..restore();
    }
  }

  void _leaves(
    Path shape,
    double length,
    Tangent? Function(double) tangent,
    double drawn,
    double h,
  ) {
    for (var i = 0; i < 6; i++) {
      final at = 0.16 + i * 0.145;
      final grow = Curves.easeOutBack.transform(
        ((drawn - at) / 0.14).clamp(0, 1),
      );
      if (grow <= 0) continue;
      final tan = tangent(length * at);
      if (tan == null) continue;
      final side = i.isEven ? -1.0 : 1.0;
      final a = math.atan2(tan.vector.dy, tan.vector.dx) + side * 0.85;
      final long = h * (0.72 - i * 0.05) * grow;
      final from = tan.position;
      final way = Offset(math.cos(a), math.sin(a));
      final across = Offset(-way.dy, way.dx) * (long * 0.3);
      final tip = from + way * long;
      final belly = from + way * (long * 0.45);
      shape
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(
          belly.dx + across.dx,
          belly.dy + across.dy,
          tip.dx,
          tip.dy,
        )
        ..quadraticBezierTo(
          belly.dx - across.dx,
          belly.dy - across.dy,
          from.dx,
          from.dy,
        )
        ..close();
    }
  }

  @override
  bool shouldRepaint(_FlourishPainter old) =>
      old.t != t || old.style != style || old.color != color || old.nib != nib;
}
