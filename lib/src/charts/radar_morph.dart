import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A profile over several measures that reshapes as you switch subject.
///
/// Every corner keeps its axis, so the change itself shows what differs.
class RadarMorph extends StatelessWidget {
  /// Creates a radar chart.
  const RadarMorph({
    super.key,
    required this.axes,
    required this.values,
    this.size = 260,
    this.rings = 3,
    this.color = const Color(0xFF257DE0),
    this.duration = const Duration(milliseconds: 900),
    this.stagger = 0.35,
    this.curve = const SpringCurve(damping: 0.72),
    this.semanticLabel = 'Profile',
  });

  /// Names of the measures, clockwise from the top.
  final List<String> axes;

  /// Value on each axis, from 0 to 1.
  final List<double> values;

  /// Side of the chart, labels included.
  final double size;

  /// Number of grid rings.
  final int rings;

  /// Shape colour.
  final Color color;

  /// Length of a change, stagger included.
  final Duration duration;

  /// Share of [duration] spread around the axes.
  final double stagger;

  /// Easing of each corner.
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    assert(axes.length == values.length, 'One value per axis');
    assert(axes.length > 2, 'A radar needs at least three axes');
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      value: [
        for (final (i, v) in values.indexed) '${axes[i]} ${(v * 100).round()}%',
      ].join(', '),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ValuesBuilder(
          values: values,
          duration: duration,
          stagger: stagger,
          curve: curve,
          fromZero: true,
          builder: (context, shown) => CustomPaint(
            size: Size.square(size),
            painter: _RadarPainter(
              axes: axes,
              values: shown,
              rings: rings,
              color: color,
              paper: scheme.surface,
              grid: scheme.onSurface.withValues(alpha: 0.15),
              style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: 13,
                height: 1.2,
                letterSpacing: 0,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.axes,
    required this.values,
    required this.rings,
    required this.color,
    required this.paper,
    required this.grid,
    required this.style,
  });

  final List<String> axes;
  final List<double> values;
  final int rings;
  final Color color;
  final Color paper;
  final Color grid;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final n = axes.length;
    final c = size.center(Offset.zero);
    final labels = [
      for (final a in axes)
        TextPainter(
          text: TextSpan(text: a, style: style),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(),
    ];
    final widest = labels.fold(0.0, (w, l) => math.max(w, l.width));
    final r = math.max(
      10.0,
      math.min(size.width / 2 - widest * 0.72 - 6, size.height / 2 - 26),
    );
    Offset on(int i, double v) =>
        c + Offset.fromDirection(-math.pi / 2 + i * math.pi * 2 / n, r * v);
    Path shape(double Function(int i) value) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = on(i, value(i));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      return path..close();
    }

    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = grid;
    for (var k = 1; k <= rings; k++) {
      canvas.drawPath(shape((_) => k / rings), thin);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, on(i, 1), thin);
      final dir = on(i, 1) - c;
      final l = labels[i];
      final u = dir / r;
      l
        ..paint(
          canvas,
          on(i, 1) +
              u * 9 +
              Offset((u.dx - 1) * l.width / 2, (u.dy - 1) * l.height / 2),
        )
        ..dispose();
    }

    // A spring may pass the rim or the centre; never draw a false extreme.
    double v(int i) => values[i].clamp(0.0, 1.0);
    canvas
      ..drawPath(shape(v), Paint()..color = color.withValues(alpha: 0.16))
      ..drawPath(
        shape(v),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    for (var i = 0; i < n; i++) {
      canvas
        ..drawCircle(on(i, v(i)), 6.5, Paint()..color = paper)
        ..drawCircle(on(i, v(i)), 4.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => true;
}
