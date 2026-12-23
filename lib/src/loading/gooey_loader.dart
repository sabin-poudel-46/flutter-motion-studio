import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Loader in which orbiting drops merge and split like mercury.
class GooeyLoader extends StatefulWidget {
  /// Creates a gooey loader.
  const GooeyLoader({
    super.key,
    this.size = 120,
    this.color,
    this.drops = 3,
    this.period = const Duration(milliseconds: 2400),
    this.viscosity = 1,
    this.semanticLabel = 'Loading',
  }) : assert(drops > 0);

  /// Side of the square it occupies.
  final double size;

  /// Liquid colour. Defaults to primary.
  final Color? color;

  /// Number of orbiting drops.
  final int drops;

  /// Time for one loop.
  final Duration period;

  /// How readily drops merge. Higher values bridge wider gaps.
  final double viscosity;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<GooeyLoader> createState() => _GooeyLoaderState();
}

class _GooeyLoaderState extends State<GooeyLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.loop(context, _controller, rest: 0.1);
  }

  @override
  void didUpdateWidget(GooeyLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller
        ..stop()
        ..duration = widget.period;
      Motion.loop(context, _controller, rest: 0.1);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GooPainter(
          _controller,
          widget.color ?? Theme.of(context).colorScheme.primary,
          widget.drops,
          widget.viscosity,
        ),
      ),
    ),
  );
}

class _GooPainter extends CustomPainter {
  _GooPainter(this.time, this.color, this.drops, this.viscosity)
    : super(repaint: time);

  final Animation<double> time;
  final Color color;
  final int drops;
  final double viscosity;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    final c = size.center(Offset.zero);
    final t = time.value * math.pi * 2;
    // Everything goes into one path, so overlaps stay a single flat colour
    // even when that colour is translucent.
    final goo = Path()..fillType = PathFillType.nonZero;
    void drop(_Drop d) =>
        goo.addOval(Rect.fromCircle(center: d.center, radius: d.radius));

    final core = _Drop(c, u * (0.15 + 0.02 * math.sin(t * 2)));
    final ring = [
      for (var i = 0; i < drops; i++)
        _Drop(
          c +
              Offset.fromDirection(
                t +
                    i * math.pi * 2 / drops +
                    0.5 * math.sin(t + i * math.pi * 2 / drops),
                u * (0.23 + 0.12 * math.sin(t * 2 + i * math.pi * 4 / drops)),
              ),
          u * (0.085 + 0.02 * math.cos(t + i * math.pi * 2 / drops)),
        ),
    ];
    drop(core);
    for (final (i, d) in ring.indexed) {
      drop(d);
      _bridge(goo, core, d, u);
      for (final other in ring.skip(i + 1)) {
        _bridge(goo, d, other, u);
      }
    }
    canvas.drawPath(goo, Paint()..color = color);
  }

  /// Adds the neck of liquid between two drops.
  ///
  /// The neck leaves each circle along its tangent, so the outline has no
  /// corner where they meet. It narrows to nothing as the drops separate.
  void _bridge(Path goo, _Drop a, _Drop b, double u) {
    final gap = b.center - a.center;
    final d = gap.distance;
    final touching = a.radius + b.radius;
    if (d <= (a.radius - b.radius).abs() || d == 0) return;
    final stretch = ((d - touching) / (u * 0.13 * viscosity)).clamp(0.0, 1.0);
    if (stretch >= 1) return;

    // Half-angles at which the circles already overlap.
    var insideA = 0.0;
    var insideB = 0.0;
    if (d < touching) {
      final a2 = a.radius * a.radius;
      final b2 = b.radius * b.radius;
      insideA = math.acos(
        ((a2 + d * d - b2) / (2 * a.radius * d)).clamp(-1.0, 1.0),
      );
      insideB = math.acos(
        ((b2 + d * d - a2) / (2 * b.radius * d)).clamp(-1.0, 1.0),
      );
    }
    final spread = 0.5 * (1 - stretch * stretch);
    final tangent = math.acos(((a.radius - b.radius) / d).clamp(-1.0, 1.0));
    final openA = insideA + (tangent - insideA) * spread;
    final openB = insideB + (math.pi - insideB - tangent) * spread;
    final heading = gap.direction;

    final a1 = heading + openA;
    final a2 = heading - openA;
    final b1 = heading + math.pi - openB;
    final b2 = heading - math.pi + openB;
    final p1 = a.center + Offset.fromDirection(a1, a.radius);
    final p2 = a.center + Offset.fromDirection(a2, a.radius);
    final q1 = b.center + Offset.fromDirection(b1, b.radius);
    final q2 = b.center + Offset.fromDirection(b2, b.radius);

    // Longer handles pinch the neck harder. Past this limit its two sides
    // would cross in the middle.
    final width = a.radius * math.sin(openA) + b.radius * math.sin(openB);
    final pull = a.radius * math.cos(openA) + b.radius * math.cos(openB);
    final limit = pull <= 0 ? double.infinity : 1.1 * width / pull;
    final handle = math.min(
      limit,
      math.min(spread * 2.4, (p1 - q1).distance / touching) *
          math.min(1, d * 2 / touching),
    );
    Offset reach(Offset from, double angle, double radius) =>
        from + Offset.fromDirection(angle, radius * handle);
    const quarter = math.pi / 2;
    final h1 = reach(p1, a1 - quarter, a.radius);
    final h2 = reach(q1, b1 + quarter, b.radius);
    final h3 = reach(q2, b2 - quarter, b.radius);
    final h4 = reach(p2, a2 + quarter, a.radius);
    // Wound the same way as the ovals, so overlaps never cancel out.
    goo
      ..moveTo(p2.dx, p2.dy)
      ..cubicTo(h4.dx, h4.dy, h3.dx, h3.dy, q2.dx, q2.dy)
      ..lineTo(q1.dx, q1.dy)
      ..cubicTo(h2.dx, h2.dy, h1.dx, h1.dy, p1.dx, p1.dy)
      ..close();
  }

  @override
  bool shouldRepaint(_GooPainter old) =>
      old.color != color || old.drops != drops || old.viscosity != viscosity;
}

class _Drop {
  const _Drop(this.center, this.radius);
  final Offset center;
  final double radius;
}
