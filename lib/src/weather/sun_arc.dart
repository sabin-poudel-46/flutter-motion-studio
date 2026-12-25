import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// The sun's path across the day. Drag it, or let the time move it.
///
/// Sky, light and glow all follow from one number: where the sun is.
class SunArc extends StatefulWidget {
  /// Creates a sun arc.
  const SunArc({
    super.key,
    required this.position,
    this.onChanged,
    this.height = 250,
    this.sunSize = 34,
    this.startLabel = 'Sunrise',
    this.endLabel = 'Sunset',
    this.duration = const Duration(milliseconds: 1400),
    this.curve = MotionCurves.move,
    this.semanticLabel = 'Sun position',
  });

  /// Where the sun is: 0 at sunrise, 1 at sunset. Values a little outside put
  /// it below the horizon.
  final double position;

  /// Called while the sun is dragged. Null makes it display only.
  final ValueChanged<double>? onChanged;

  /// Total height.
  final double height;

  /// Sun diameter.
  final double sunSize;

  /// Label where the sun rises, usually a time.
  final String startLabel;

  /// Label where the sun sets.
  final String endLabel;

  /// Time to travel to a new position.
  final Duration duration;

  /// Easing of the way to a new position.
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<SunArc> createState() => _SunArcState();
}

class _SunArcState extends State<SunArc> {
  bool _dragging = false;

  void _drag(double x) {
    final w = context.size?.width ?? 1;
    widget.onChanged!(((x - w * 0.14) / (w * 0.72)).clamp(-0.12, 1.12));
  }

  @override
  Widget build(BuildContext context) {
    final can = widget.onChanged != null;
    void nudge(double by) =>
        widget.onChanged!((widget.position + by).clamp(-0.12, 1.12));
    String say(double p) => p < 0
        ? 'Before ${widget.startLabel}'
        : p > 1
        ? 'After ${widget.endLabel}'
        : '${(p * 100).round()}% of daylight';
    return Semantics(
      slider: can,
      label: widget.semanticLabel,
      value: say(widget.position),
      increasedValue: can ? say(widget.position + 0.1) : null,
      decreasedValue: can ? say(widget.position - 0.1) : null,
      onIncrease: can ? () => nudge(0.1) : null,
      onDecrease: can ? () => nudge(-0.1) : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: can
            ? (d) {
                setState(() => _dragging = true);
                _drag(d.localPosition.dx);
              }
            : null,
        onHorizontalDragUpdate: can ? (d) => _drag(d.localPosition.dx) : null,
        onHorizontalDragEnd: can
            ? (_) => setState(() => _dragging = false)
            : null,
        onHorizontalDragCancel: can
            ? () => setState(() => _dragging = false)
            : null,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.position),
          // Under the finger it follows closely; otherwise it takes its time.
          duration: Motion.duration(
            context,
            _dragging ? const Duration(milliseconds: 90) : widget.duration,
          ),
          curve: _dragging ? Curves.linear : widget.curve,
          builder: (context, p, _) => SpringBuilder(
            value: _dragging ? 1 : 0,
            builder: (context, held, _) => CustomPaint(
              size: Size.fromHeight(widget.height),
              painter: _ArcPainter(
                p,
                held,
                widget.sunSize,
                widget.startLabel,
                widget.endLabel,
                DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 14,
                  height: 1.2,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.p, this.held, this.sun, this.start, this.end, this.style);

  final double p;
  final double held;
  final double sun;
  final String start;
  final String end;
  final TextStyle style;

  // Sky at given heights of the sun: night, first light, golden, day.
  static const _stops = [-0.3, 0.0, 0.32, 1.0];
  static const _high = [
    Color(0xFF111A3E),
    Color(0xFF3E4C8E),
    Color(0xFF4F8FD0),
    Color(0xFF2E87DB),
  ];
  static const _low = [
    Color(0xFF33407A),
    Color(0xFFF08A5D),
    Color(0xFFFFC27A),
    Color(0xFF9AD5F5),
  ];
  static const _land = [
    Color(0xFF0D142E),
    Color(0xFF3A2C4C),
    Color(0xFF3F6152),
    Color(0xFF3F8A5E),
  ];

  static Color _at(List<Color> colors, double h) {
    for (var i = 1; i < _stops.length; i++) {
      if (h <= _stops[i]) {
        final t = ((h - _stops[i - 1]) / (_stops[i] - _stops[i - 1])).clamp(
          0.0,
          1.0,
        );
        return Color.lerp(colors[i - 1], colors[i], t)!;
      }
    }
    return colors.last;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final horizon = h * 0.74;
    Offset at(double p) => Offset(
      w * (0.14 + 0.72 * p),
      horizon - math.sin(p * math.pi) * (horizon - sun - 22),
    );
    final light = math.sin(p.clamp(-0.4, 1.4) * math.pi).clamp(-1.0, 1.0);
    final sky = Rect.fromLTWH(0, 0, w, horizon + 12);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(
        sky.inflate(1),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_at(_high, light), _at(_low, light)],
          ).createShader(sky),
      );

    // Path of the day: what is done is solid, what is left is dotted.
    final trail = Path()..moveTo(at(0).dx, at(0).dy);
    final to = p.clamp(0.0, 1.0);
    for (var i = 1; i <= 40; i++) {
      final q = at(to * i / 40);
      trail.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(
      trail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );
    for (var i = 0; i <= 36; i++) {
      final q = i / 36;
      if (q <= to) continue;
      canvas.drawCircle(
        at(q),
        1.5,
        Paint()..color = Colors.white.withValues(alpha: 0.6),
      );
    }

    final c = at(p);
    final warm = Color.lerp(
      const Color(0xFFFF7A45),
      const Color(0xFFFFE27A),
      light.clamp(0.0, 1.0),
    )!;
    final r = sun / 2 * (1 + 0.22 * held);
    for (var i = 3; i > 0; i--) {
      canvas.drawCircle(
        c,
        r + i * (9 + 5 * light.clamp(0.0, 1.0)),
        Paint()..color = warm.withValues(alpha: 0.16),
      );
    }
    canvas.drawCircle(c, r, Paint()..color = warm);

    // Land covers the sun, so it truly sets.
    final land = Path()
      ..moveTo(0, horizon)
      ..cubicTo(w * 0.25, horizon - 9, w * 0.42, horizon + 9, w * 0.6, horizon)
      ..cubicTo(w * 0.78, horizon - 9, w * 0.9, horizon + 5, w, horizon)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas
      ..drawPath(land, Paint()..color = _at(_land, light))
      ..restore();
    for (final (text, x) in [(start, 0.14), (end, 0.86)]) {
      final label = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: w * 0.45);
      label
        ..paint(
          canvas,
          Offset(
            (w * x - label.width / 2).clamp(
              12.0,
              math.max(12.0, w - label.width - 12),
            ),
            horizon + (h - horizon) / 2 - label.height / 2,
          ),
        )
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) => true;
}
