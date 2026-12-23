import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Streaks carried by a flowing wind.
///
/// Direction and speed glide to new values, and the streaks bend round to
/// follow, as they would in air.
class WindField extends StatefulWidget {
  /// Creates a wind field.
  const WindField({
    super.key,
    required this.direction,
    required this.speed,
    this.count = 130,
    this.trail = 14,
    this.turbulence = 0.5,
    this.color = Colors.white,
    this.strokeWidth = 2,
    this.child,
    this.semanticLabel = 'Wind',
  });

  /// Direction the wind blows toward, in degrees clockwise from the right.
  final double direction;

  /// Strength from 0 (calm) to 1 (gale).
  final double speed;

  /// Number of streaks.
  final int count;

  /// Points in each streak.
  final int trail;

  /// How much the flow meanders, from 0 to 1.
  final double turbulence;

  /// Streak colour.
  final Color color;

  /// Streak thickness.
  final double strokeWidth;

  /// Content over the field.
  final Widget? child;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<WindField> createState() => _WindFieldState();
}

class _WindFieldState extends State<WindField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final math.Random _random = math.Random(4);
  List<_Streak> _streaks = [];
  Size _size = Size.zero;
  double _time = 0;
  double _owed = 0;
  Duration _last = Duration.zero;
  late double _angle = widget.direction * math.pi / 180;
  late double _speed = widget.speed.clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  void _resize(Size size) {
    if (size == _size && _streaks.length == widget.count) return;
    _size = size;
    _streaks = [for (var i = 0; i < widget.count; i++) _spawn()];
    // Starts mid-flow instead of with a row of dots.
    for (var i = 0; i < widget.trail * 4 + 20; i++) {
      _step(1 / 60);
    }
  }

  _Streak _spawn() => _Streak(
    Offset(
      _random.nextDouble() * (_size.width + 80) - 40,
      _random.nextDouble() * (_size.height + 80) - 40,
    ),
    1.2 + _random.nextDouble() * 2.6,
    0.65 + 0.7 * _random.nextDouble(),
  );

  void _sync() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      _angle = widget.direction * math.pi / 180;
      _speed = widget.speed.clamp(0.0, 1.0);
      _streaks = [];
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WindField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trail != widget.trail) _streaks = [];
    if (Motion.reduced(context)) _sync();
  }

  void _tick(Duration now) {
    _owed += ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    while (_owed >= 1 / 60) {
      _step(1 / 60);
      _owed -= 1 / 60;
    }
    _frame.value++;
  }

  void _step(double dt) {
    _time += dt;
    final goal = widget.direction * math.pi / 180;
    final turn = math.atan2(math.sin(goal - _angle), math.cos(goal - _angle));
    _angle += turn * (1 - math.exp(-dt * 2.2));
    _speed +=
        (widget.speed.clamp(0.0, 1.0) - _speed) * (1 - math.exp(-dt * 2.2));
    final flow = 26 + 330 * _speed;
    for (var i = 0; i < _streaks.length; i++) {
      final s = _streaks[i];
      final p = s.points.last;
      // Two slow waves crossing give eddies without a noise texture.
      final bend =
          math.sin(p.dx * 0.011 + _time * 0.5) +
          math.sin(p.dy * 0.017 - _time * 0.37 + p.dx * 0.004);
      final a = _angle + bend * 0.42 * widget.turbulence;
      s
        ..age += dt
        ..points.add(p + Offset.fromDirection(a, flow * s.pace * dt));
      if (s.points.length > widget.trail) s.points.removeAt(0);
      final tail = s.points.first;
      final gone =
          s.age > s.life ||
          tail.dx < -60 ||
          tail.dy < -60 ||
          tail.dx > _size.width + 60 ||
          tail.dy > _size.height + 60;
      if (gone) _streaks[i] = _spawn();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    value: '${(widget.speed.clamp(0, 1) * 100).round()}% strength',
    child: LayoutBuilder(
      builder: (context, box) {
        _resize(box.biggest);
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _WindPainter(
                    _frame,
                    this,
                    widget.color,
                    widget.strokeWidth,
                  ),
                ),
              ),
            ),
            ?widget.child,
          ],
        );
      },
    ),
  );
}

class _Streak {
  _Streak(Offset start, this.life, this.pace) : points = [start];
  final List<Offset> points;
  final double life;
  final double pace;
  double age = 0;
}

class _WindPainter extends CustomPainter {
  _WindPainter(Listenable frame, this.wind, this.color, this.stroke)
    : super(repaint: frame);

  final _WindFieldState wind;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Segments are sorted into a few levels of opacity and each level is one
    // draw call.
    const levels = 7;
    final buckets = List.generate(levels, (_) => <double>[]);
    for (final s in wind._streaks) {
      final fade = math.min(1.0, math.min(s.age, s.life - s.age) / 0.4);
      final n = s.points.length;
      for (var i = 1; i < n; i++) {
        final a = fade * i / n;
        final level = (a * levels).floor().clamp(0, levels - 1);
        buckets[level]
          ..add(s.points[i - 1].dx)
          ..add(s.points[i - 1].dy)
          ..add(s.points[i].dx)
          ..add(s.points[i].dy);
      }
    }
    for (final (i, bucket) in buckets.indexed) {
      if (bucket.isEmpty) continue;
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.fromList(bucket),
        Paint()
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt
          ..color = color.withValues(alpha: 0.9 * (i + 1) / levels),
      );
    }
  }

  @override
  bool shouldRepaint(_WindPainter old) =>
      old.color != color || old.stroke != stroke || old.wind != wind;
}
