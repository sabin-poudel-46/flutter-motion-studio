import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// How a [MorphChart] draws its values.
enum ChartShape {
  /// Columns from a zero baseline. For comparing amounts.
  bars,

  /// Points joined by a line. For reading a trend.
  line,
}

/// One series that turns from columns into a line and back.
///
/// Each column shrinks onto its own point before the points are joined, so the
/// viewer never loses track of which value is which. The scale does not change
/// while the shape does.
class MorphChart extends StatelessWidget {
  /// Creates a chart.
  const MorphChart({
    super.key,
    required this.values,
    required this.labels,
    required this.shape,
    this.maximum,
    this.height = 200,
    this.barWidth = 22,
    this.color = const Color(0xFF257DE0),
    this.duration = const Duration(milliseconds: 1000),
    this.format,
    this.semanticLabel = 'Chart',
  });

  /// Values, zero or above.
  final List<double> values;

  /// Label under each value.
  final List<String> labels;

  /// Current form.
  final ChartShape shape;

  /// Top of the scale. Defaults to a round number above the largest value.
  final double? maximum;

  /// Total height, labels included.
  final double height;

  /// Widest a column may be.
  final double barWidth;

  /// Colour of the marks.
  final Color color;

  /// Length of a change of shape or data.
  final Duration duration;

  /// Formats a value. Defaults to a whole number.
  final String Function(double value)? format;

  /// Accessibility label.
  final String semanticLabel;

  /// A round number at or above [v].
  static double _ceiling(double v) {
    if (v <= 0) return 1;
    final unit = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final step in const [1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]) {
      if (v <= step * unit * 1.0001) return step * unit;
    }
    return 10 * unit;
  }

  @override
  Widget build(BuildContext context) {
    assert(values.length == labels.length, 'One label per value');
    final scheme = Theme.of(context).colorScheme;
    final write = format ?? (double v) => v.round().toString();
    final top = maximum ?? _ceiling(values.fold(0, math.max));
    final base = DefaultTextStyle.of(context).style;
    return Semantics(
      label: semanticLabel,
      value: [for (final (i, v) in values.indexed) '${labels[i]} ${write(v)}']
          .join(', '),
      child: ExcludeSemantics(
        child: ValuesBuilder(
          values: [...values, top],
          duration: duration,
          builder: (context, shown) => TweenAnimationBuilder<double>(
            tween: Tween(end: shape == ChartShape.line ? 1 : 0),
            duration: Motion.duration(context, duration),
            builder: (context, t, _) => CustomPaint(
              size: Size.fromHeight(height),
              painter: _MorphPainter(
                values: shown.sublist(0, shown.length - 1),
                top: shown.last,
                labels: labels,
                t: t,
                barWidth: barWidth,
                color: color,
                paper: scheme.surface,
                grid: scheme.onSurface.withValues(alpha: 0.13),
                style: base.copyWith(
                  fontSize: 12,
                  height: 1.2,
                  letterSpacing: 0,
                  color: scheme.onSurfaceVariant,
                ),
                strong: scheme.onSurface,
                write: write,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MorphPainter extends CustomPainter {
  _MorphPainter({
    required this.values,
    required this.top,
    required this.labels,
    required this.t,
    required this.barWidth,
    required this.color,
    required this.paper,
    required this.grid,
    required this.style,
    required this.strong,
    required this.write,
  });

  final List<double> values;
  final double top;
  final List<String> labels;
  final double t;
  final double barWidth;
  final Color color;
  final Color paper;
  final Color grid;
  final TextStyle style;
  final Color strong;
  final String Function(double) write;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    TextPainter text(String s, [TextStyle? style]) => TextPainter(
      text: TextSpan(text: s, style: style ?? this.style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    const ticks = 2;
    final tickText = [
      for (var i = 0; i <= ticks; i++) text(write(top * i / ticks)),
    ];
    final gutter = tickText.fold(0.0, (w, p) => math.max(w, p.width)) + 10;
    final plot = Rect.fromLTRB(gutter, 22, size.width, size.height - 24);
    double y(double v) => plot.bottom - plot.height * v / math.max(1e-9, top);
    for (final (i, p) in tickText.indexed) {
      final at = y(top * i / ticks);
      canvas.drawLine(
        Offset(plot.left, at),
        Offset(plot.right, at),
        Paint()
          ..strokeWidth = 1
          ..color = grid,
      );
      p
        ..paint(canvas, Offset(gutter - 10 - p.width, at - p.height / 2))
        ..dispose();
    }

    // Columns gather onto their points first; only then are points joined.
    final gather = const Interval(
      0,
      0.6,
      curve: Curves.easeInOutCubic,
    ).transform(t);
    final join = const Interval(0.5, 1, curve: Curves.easeInOut).transform(t);
    final slot = plot.width / values.length;
    final wide = math.min(barWidth, slot * 0.7);
    final points = [
      for (final (i, v) in values.indexed)
        Offset(plot.left + slot * (i + 0.5), y(v)),
    ];

    if (join > 0 && points.length > 1) {
      final line = Path()..moveTo(points[0].dx, points[0].dy);
      for (final p in points.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }
      final metric = line.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * join),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }

    const dot = 9.0;
    final most = values.indexed.reduce((a, b) => b.$2 > a.$2 ? b : a).$1;
    for (final (i, p) in points.indexed) {
      final w = wide + (dot - wide) * gather;
      final full = plot.bottom - p.dy;
      final h = full + (dot - full) * gather;
      final box = Rect.fromLTWH(p.dx - w / 2, p.dy - dot / 2 * gather, w, h);
      final cap = Radius.circular(4 + 0.5 * gather);
      final foot = Radius.circular(dot / 2 * gather);
      final mark = RRect.fromRectAndCorners(
        box,
        topLeft: cap,
        topRight: cap,
        bottomLeft: foot,
        bottomRight: foot,
      );
      if (join > 0) {
        canvas.drawRRect(mark.inflate(2 * join), Paint()..color = paper);
      }
      canvas.drawRRect(mark, Paint()..color = color);
      final label = text(labels[i]);
      label
        ..paint(canvas, Offset(p.dx - label.width / 2, plot.bottom + 8))
        ..dispose();
      if (i == most) {
        final value = text(
          write(values[i]),
          style.copyWith(
            fontSize: 14,
            color: strong,
            fontWeight: FontWeight.w700,
          ),
        );
        value
          ..paint(
            canvas,
            Offset(p.dx - value.width / 2, p.dy - 20 - 4 * gather),
          )
          ..dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_MorphPainter old) => true;
}
