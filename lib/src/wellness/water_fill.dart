import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A glass that fills with water. Each pour lands, splashes and sloshes until
/// the surface is calm again.
class WaterFill extends StatefulWidget {
  /// Creates a glass filled to [level].
  const WaterFill({
    super.key,
    required this.level,
    this.width = 170,
    this.height = 230,
    this.color = const Color(0xFF35A7E0),
    this.glassColor,
    this.child,
    this.splash = 1,
    this.damping = 1.5,
    this.semanticLabel = 'Water',
  });

  /// How full the glass is, from 0 to 1.
  final double level;

  /// Glass width.
  final double width;

  /// Glass height.
  final double height;

  /// Water colour.
  final Color color;

  /// Glass colour. Defaults to a faint tone of the text colour.
  final Color? glassColor;

  /// Shown over the glass, such as an amount.
  final Widget? child;

  /// Strength of the splash. Zero gives a smooth rise.
  final double splash;

  /// How quickly waves die down.
  final double damping;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<WaterFill> createState() => _WaterFillState();
}

class _WaterFillState extends State<WaterFill>
    with SingleTickerProviderStateMixin {
  static const _n = 40;

  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final List<double> _y = List.filled(_n, 0);
  final List<double> _v = List.filled(_n, 0);
  late double _level = widget.level.clamp(0.0, 1.0);
  double _stream = 0;
  double _phase = 0;
  double _owed = 0;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(WaterFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level == widget.level) return;
    if (Motion.reduced(context)) {
      _level = widget.level.clamp(0.0, 1.0);
      _y.fillRange(0, _n, 0);
      _v.fillRange(0, _n, 0);
      _stream = 0;
      _ticker.stop();
      _frame.value++;
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    _phase += dt;
    _owed += dt;
    while (_owed >= 1 / 120) {
      _step(1 / 120);
      _owed -= 1 / 120;
    }
    final goal = widget.level.clamp(0.0, 1.0);
    final calm =
        (goal - _level).abs() < 0.0015 &&
        _stream < 0.01 &&
        _y.every((y) => y.abs() < 0.25) &&
        _v.every((v) => v.abs() < 4);
    if (calm) {
      _level = goal;
      _y.fillRange(0, _n, 0);
      _v.fillRange(0, _n, 0);
      _stream = 0;
      _ticker.stop();
    }
    _frame.value++;
  }

  void _step(double dt) {
    final goal = widget.level.clamp(0.0, 1.0);
    final gap = goal - _level;
    final pouring = gap > 0.012;
    _stream += ((pouring ? 1 : 0) - _stream) * (1 - math.exp(-dt * 14));
    // Rises only once the stream has landed; drains without one.
    final speed = gap > 0 ? 0.42 * math.min(1, _stream * 1.2) : 0.75;
    final move = speed * dt;
    _level += gap.abs() < move ? gap : gap.sign * math.min(move, gap.abs());

    // The wave equation on a row of columns with reflecting walls.
    final before = [..._y];
    for (var i = 0; i < _n; i++) {
      final left = before[math.max(0, i - 1)];
      final right = before[math.min(_n - 1, i + 1)];
      _v[i] += ((left + right - 2 * before[i]) * 2600 - before[i] * 26) * dt;
      _v[i] *= math.exp(-widget.damping * dt);
    }
    if (pouring && _stream > 0.6) {
      final hit = _n ~/ 2 + (math.sin(_phase * 9) * 2).round();
      for (var d = -3; d <= 3; d++) {
        final share = math.exp(-d * d / 4.0);
        _v[hit + d] +=
            (2600 + 2000 * math.sin(_phase * 23)) * share * dt * widget.splash;
      }
    }
    var mean = 0.0;
    for (var i = 0; i < _n; i++) {
      _y[i] += _v[i] * dt;
      mean += _y[i] / _n;
    }
    // Waves move water about; they never add any.
    for (var i = 0; i < _n; i++) {
      _y[i] = (_y[i] - mean).clamp(-26.0, 26.0);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.semanticLabel,
      value: '${(widget.level.clamp(0, 1) * 100).round()}%',
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _WaterPainter(
                    _frame,
                    this,
                    widget.color,
                    widget.glassColor ??
                        scheme.onSurface.withValues(alpha: 0.22),
                  ),
                ),
              ),
            ),
            ?widget.child,
          ],
        ),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter(Listenable frame, this.water, this.color, this.glass)
    : super(repaint: frame);

  final _WaterFillState water;
  final Color color;
  final Color glass;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const wall = 6.0;
    const top = 14.0;
    final inset = w * 0.1;
    Path cup(double d) {
      final r = 24.0 - d;
      return Path()
        ..moveTo(d, top)
        ..lineTo(inset + d - r * 0.06, h - r - d)
        ..quadraticBezierTo(inset + d, h - d, inset + r + d, h - d)
        ..lineTo(w - inset - r - d, h - d)
        ..quadraticBezierTo(
          w - inset - d,
          h - d,
          w - inset - d + r * 0.06,
          h - r - d,
        )
        ..lineTo(w - d, top);
    }

    final inside = cup(wall)..close();
    canvas.drawPath(
      cup(wall / 2)..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.4),
    );

    final depth = h - wall - top - 12;
    final level = water._level;
    final surface = h - wall - depth * level;
    final ys = water._y;
    double at(int i) => surface - ys[i] * math.min(1, level * 5);
    Path body(double shift, double scale) {
      final path = Path()..moveTo(0, h);
      final n = ys.length;
      double yy(int i) => surface + shift - (surface - at(i)) * scale;
      path.lineTo(0, yy(0));
      for (var i = 0; i < n - 1; i++) {
        final x0 = w * i / (n - 1);
        final x1 = w * (i + 1) / (n - 1);
        path.quadraticBezierTo(
          x0,
          yy(i),
          (x0 + x1) / 2,
          (yy(i) + yy(i + 1)) / 2,
        );
      }
      return path
        ..lineTo(w, yy(n - 1))
        ..lineTo(w, h)
        ..close();
    }

    canvas
      ..save()
      ..clipPath(inside);
    if (level > 0.001) {
      final pour = water._stream;
      if (pour > 0.02) _pour(canvas, w, surface, pour);
      // The far edge of the surface moves a little against the near one.
      canvas
        ..drawPath(
          body(-5, -0.6),
          Paint()..color = Color.lerp(color, Colors.white, 0.45)!,
        )
        ..drawPath(
          body(0, 1),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, Color.lerp(color, Colors.black, 0.22)!],
            ).createShader(Rect.fromLTRB(0, surface, w, h)),
        );
    } else if (water._stream > 0.02) {
      _pour(canvas, w, h, water._stream);
    }
    canvas
      ..restore()
      ..drawPath(
        cup(wall / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = wall
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = glass,
      )
      ..drawLine(
        Offset(w * 0.17, h * 0.2),
        Offset(w * 0.215, h * 0.62),
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.45),
      );
  }

  void _pour(Canvas canvas, double w, double to, double amount) {
    final half = 6.5 * amount;
    final sway = math.sin(water._phase * 13) * 1.2;
    canvas.drawPath(
      Path()
        ..moveTo(w / 2 - half, 0)
        ..quadraticBezierTo(
          w / 2 - half * 0.5 + sway,
          to / 2,
          w / 2 - half * 0.6,
          to + 14,
        )
        ..lineTo(w / 2 + half * 0.6, to + 14)
        ..quadraticBezierTo(w / 2 + half * 0.5 + sway, to / 2, w / 2 + half, 0)
        ..close(),
      Paint()..color = Color.lerp(color, Colors.white, 0.3)!,
    );
  }

  @override
  bool shouldRepaint(_WaterPainter old) =>
      old.color != color || old.glass != glass;
}
