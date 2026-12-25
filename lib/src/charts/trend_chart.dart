import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A trend that draws itself once, then answers to your finger.
///
/// While you drag, a crosshair snaps to the nearest reading and [header] shows
/// its value. The line itself never bends or bounces: only the pointer does.
class TrendChart extends StatefulWidget {
  /// Creates a trend chart.
  const TrendChart({
    super.key,
    required this.values,
    this.labels = const [],
    required this.header,
    this.onScrub,
    this.minimum,
    this.maximum,
    this.height = 170,
    this.color = const Color(0xFF257DE0),
    this.strokeWidth = 2.5,
    this.drawDuration = const Duration(milliseconds: 1100),
    this.curve = MotionCurves.move,
    this.semanticLabel = 'Trend',
  });

  /// Readings at equal intervals.
  final List<double> values;

  /// Name of each reading, such as a date. May be empty.
  final List<String> labels;

  /// Builds the readout for the given reading. Gets the last one when idle.
  final Widget Function(BuildContext context, int index) header;

  /// Called with the reading under the finger, and null when it lifts.
  final ValueChanged<int?>? onScrub;

  /// Bottom of the scale. Defaults to a little below the lowest reading. The
  /// area under the line is filled only when this is zero.
  final double? minimum;

  /// Top of the scale. Defaults to a little above the highest reading.
  final double? maximum;

  /// Height of the plot.
  final double height;

  /// Line colour.
  final Color color;

  /// Line thickness.
  final double strokeWidth;

  /// Time to draw the line when it first appears.
  final Duration drawDuration;

  /// Easing of the drawing.
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> with MotionTickers {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: widget.drawDuration,
  );
  int? _index;
  bool _started = false;

  int get _shown =>
      (_index ?? widget.values.length - 1).clamp(0, widget.values.length - 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.play(context, _draw);
  }

  void _scrub(double x) {
    final width = context.size?.width ?? 1;
    final last = widget.values.length - 1;
    final next = (x / math.max(1, width) * last).round().clamp(0, last);
    if (next == _index) return;
    setState(() => _index = next);
    widget.onScrub?.call(next);
  }

  void _release() {
    if (_index == null) return;
    setState(() => _index = null);
    widget.onScrub?.call(null);
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  String _say(int i) {
    final v = widget.values[i];
    final number = v == v.roundToDouble() ? '${v.round()}' : '$v';
    return i < widget.labels.length ? '${widget.labels[i]}, $number' : number;
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.values.length > 1, 'A trend needs at least two values');
    final scheme = Theme.of(context).colorScheme;
    final low = widget.values.reduce(math.min);
    final high = widget.values.reduce(math.max);
    final margin = math.max(1e-6, (high - low) * 0.12);
    final last = widget.values.length - 1;
    void step(int by) {
      final next = (_shown + by).clamp(0, last);
      setState(() => _index = next);
      widget.onScrub?.call(next);
    }

    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: _say(_shown),
      increasedValue: _say(math.min(last, _shown + 1)),
      decreasedValue: _say(math.max(0, _shown - 1)),
      onIncrease: () => step(1),
      onDecrease: () => step(-1),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          widget.header(context, _shown),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (d) => _scrub(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => _scrub(d.localPosition.dx),
            onHorizontalDragEnd: (_) => _release(),
            onHorizontalDragCancel: _release,
            child: ValuesBuilder(
              values: [
                ...widget.values,
                widget.minimum ?? low - margin,
                widget.maximum ?? high + margin,
              ],
              builder: (context, shown) => SpringBuilder(
                value: _shown.toDouble(),
                spring: MotionSprings.snappy,
                builder: (context, at, _) => SpringBuilder(
                  value: _index == null ? 0 : 1,
                  spring: MotionSprings.smooth,
                  builder: (context, touch, _) => RepaintBoundary(
                    child: CustomPaint(
                      size: Size.fromHeight(widget.height),
                      painter: _TrendPainter(
                        draw: _draw,
                        curve: widget.curve,
                        values: shown.sublist(0, shown.length - 2),
                        low: shown[shown.length - 2],
                        high: shown.last,
                        at: at,
                        touch: touch.clamp(0, 1),
                        color: widget.color,
                        stroke: widget.strokeWidth,
                        paper: scheme.surface,
                        grid: scheme.onSurface.withValues(alpha: 0.13),
                        ink: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.draw,
    required this.curve,
    required this.values,
    required this.low,
    required this.high,
    required this.at,
    required this.touch,
    required this.color,
    required this.stroke,
    required this.paper,
    required this.grid,
    required this.ink,
  }) : super(repaint: draw);

  final Animation<double> draw;
  final Curve curve;
  final List<double> values;
  final double low;
  final double high;
  final double at;
  final double touch;
  final Color color;
  final double stroke;
  final Color paper;
  final Color grid;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 7.0;
    final last = values.length - 1;
    final span = math.max(1e-9, high - low);
    Offset point(int i) => Offset(
      edge + (size.width - edge * 2) * i / last,
      size.height - 1 - (size.height - 2) * (values[i] - low) / span,
    );
    // The marker rides the drawn line, so it is exact between readings too.
    Offset between(double i) {
      final a = i.floor().clamp(0, last);
      final b = math.min(last, a + 1);
      return Offset.lerp(point(a), point(b), (i - a).clamp(0, 1))!;
    }

    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()..color = grid,
    );
    final t = curve.transform(draw.value);
    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i <= last; i++) {
      final p = point(i);
      line.lineTo(p.dx, p.dy);
    }
    final head = between(last * t);
    final area = Path.from(line)
      ..lineTo(size.width - edge, size.height)
      ..lineTo(edge, size.height)
      ..close();
    // Revealed left to right in step with time, which is the x axis.
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, -20, head.dx, size.height + 1))
      ..drawPath(
        area,
        // A filled area claims a baseline of zero, so it needs one.
        Paint()..color = color.withValues(alpha: low.abs() < 1e-6 ? 0.1 : 0),
      )
      ..restore()
      ..save()
      ..clipRect(Rect.fromLTRB(-20, -20, head.dx, size.height + 20))
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color,
      )
      ..restore();

    final p = t < 1 ? head : between(at.clamp(0, last.toDouble()));
    if (touch > 0) {
      canvas.drawLine(
        Offset(p.dx, 0),
        Offset(p.dx, size.height),
        Paint()
          ..strokeWidth = 1.5
          ..color = ink.withValues(alpha: 0.7 * touch),
      );
    }
    final r = 4.5 + 2 * touch;
    canvas
      ..drawCircle(p, r + 2, Paint()..color = paper)
      ..drawCircle(p, r, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}
