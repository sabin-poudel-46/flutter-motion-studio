import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Circular progress with a gradient stroke and a lit leading cap.
class ProgressRing extends StatelessWidget {
  /// Creates a progress ring.
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 180,
    this.strokeWidth = 18,
    this.colors = const [Color(0xFF5AA9E6), Color(0xFF3657E0)],
    this.trackColor,
    this.duration = const Duration(milliseconds: 1100),
    this.curve = MotionCurves.move,
    this.builder,
    this.semanticLabel = 'Progress',
  });

  /// Progress from 0 to 1.
  final double value;

  /// Diameter.
  final double size;

  /// Stroke thickness.
  final double strokeWidth;

  /// Gradient from the start of the ring to its leading edge.
  final List<Color> colors;

  /// Unfilled stroke colour.
  final Color? trackColor;

  /// Time to reach a new value.
  final Duration duration;

  /// Easing toward a new value.
  final Curve curve;

  /// Builds the centre content from the value currently on screen.
  final Widget Function(BuildContext context, double value)? builder;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    value: '${(value * 100).round()}%',
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: Motion.duration(context, duration),
      curve: curve,
      builder: (context, t, _) => CustomPaint(
        size: Size.square(size),
        painter: _ArcPainter(
          t,
          strokeWidth,
          colors,
          trackColor ??
              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: ExcludeSemantics(child: builder?.call(context, t)),
          ),
        ),
      ),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.t, this.stroke, this.colors, this.track);

  final double t;
  final double stroke;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (t <= 0) return;
    final sweep = math.pi * 2 * t;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-math.pi / 2)
      ..translate(-c.dx, -c.dy);
    final tip = c + Offset.fromDirection(sweep, r);
    canvas.drawArc(
      rect,
      0,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..shader = SweepGradient(
          colors: colors,
          stops: [
            for (var i = 0; i < colors.length; i++)
              t * i / math.max(1, colors.length - 1),
          ],
        ).createShader(rect),
    );
    canvas
      ..drawCircle(c + Offset(r, 0), stroke / 2, Paint()..color = colors.first)
      // The cap casts a shadow so it still reads when the ring overlaps itself.
      ..drawCircle(
        c + Offset.fromDirection(sweep + 0.05, r),
        stroke / 2,
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.18),
      )
      ..drawCircle(tip, stroke / 2, Paint()..color = colors.last)
      ..drawCircle(tip, stroke * 0.17, Paint()..color = const Color(0xE6FFFFFF))
      ..restore();
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.t != t ||
      old.stroke != stroke ||
      old.colors != colors ||
      old.track != track;
}
