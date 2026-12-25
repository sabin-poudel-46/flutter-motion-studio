import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Round thermostat. The marks between the room and the target light up, and
/// the face warms or cools with them.
class ThermostatDial extends StatefulWidget {
  /// Creates a thermostat.
  const ThermostatDial({
    super.key,
    required this.target,
    required this.onChanged,
    required this.current,
    this.minimum = 10,
    this.maximum = 30,
    this.step = 0.5,
    this.size = 280,
    this.coldColor = const Color(0xFF2F7DE1),
    this.warmColor = const Color(0xFFEE5A24),
    this.idleColor = const Color(0xFF2E3440),
    this.unit = '°',
    this.semanticLabel = 'Thermostat',
  }) : assert(maximum > minimum),
       assert(step > 0);

  /// Temperature to reach.
  final double target;

  /// Called while dragging, rounded to [step].
  final ValueChanged<double> onChanged;

  /// Temperature of the room.
  final double current;

  /// Lowest target.
  final double minimum;

  /// Highest target.
  final double maximum;

  /// Smallest change.
  final double step;

  /// Diameter.
  final double size;

  /// Face colour while cooling.
  final Color coldColor;

  /// Face colour while heating.
  final Color warmColor;

  /// Face colour when the target is reached.
  final Color idleColor;

  /// Written after temperatures.
  final String unit;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<ThermostatDial> createState() => _ThermostatDialState();
}

class _ThermostatDialState extends State<ThermostatDial> {
  static const _sweep = math.pi * 1.5;
  double _raw = 0;
  double _angle = 0;
  bool _held = false;

  double get _span => widget.maximum - widget.minimum;

  double _snap(double v) => ((v / widget.step).round() * widget.step).clamp(
    widget.minimum,
    widget.maximum,
  );

  double _direction(Offset p) =>
      (p - Offset(widget.size / 2, widget.size / 2)).direction;

  void _start(Offset p) => setState(() {
    _held = true;
    _raw = widget.target;
    _angle = _direction(p);
  });

  void _move(Offset p) {
    final a = _direction(p);
    final turn = math.atan2(math.sin(a - _angle), math.cos(a - _angle));
    _angle = a;
    _raw = (_raw + turn / _sweep * _span).clamp(widget.minimum, widget.maximum);
    final next = _snap(_raw);
    if (next != widget.target) widget.onChanged(next);
  }

  void _end() {
    if (_held) setState(() => _held = false);
  }

  String _write(double v) => v == v.roundToDouble()
      ? '${v.round()}${widget.unit}'
      : '${v.toStringAsFixed(1)}${widget.unit}';

  @override
  Widget build(BuildContext context) {
    final gap = widget.target - widget.current;
    final heat = gap.abs() < widget.step / 2 ? 0.0 : gap.sign;
    final face = heat == 0
        ? widget.idleColor
        : heat > 0
        ? widget.warmColor
        : widget.coldColor;
    void nudge(double by) => widget.onChanged(_snap(widget.target + by));
    final mode = heat == 0 ? 'At target' : (heat > 0 ? 'Heating' : 'Cooling');
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: '${_write(widget.target)}, $mode, room ${_write(widget.current)}',
      increasedValue: _write(_snap(widget.target + widget.step)),
      decreasedValue: _write(_snap(widget.target - widget.step)),
      onIncrease: () => nudge(widget.step),
      onDecrease: () => nudge(-widget.step),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _start(d.localPosition),
        onPanUpdate: (d) => _move(d.localPosition),
        onPanEnd: (_) => _end(),
        onPanCancel: _end,
        child: SizedBox.square(
          dimension: widget.size,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: face),
            duration: Motion.duration(
              context,
              const Duration(milliseconds: 520),
            ),
            builder: (context, face, _) => SpringBuilder(
              value: (widget.target - widget.minimum) / _span,
              spring: MotionSprings.snappy,
              builder: (context, target, _) => SpringBuilder(
                value: ((widget.current - widget.minimum) / _span).clamp(0, 1),
                spring: MotionSprings.smooth,
                builder: (context, now, _) => SpringBuilder(
                  value: _held ? 1 : 0,
                  builder: (context, held, _) => CustomPaint(
                    painter: _ThermoPainter(
                      target: target,
                      now: now,
                      held: held,
                      face: face!,
                      sweep: _sweep,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            mode,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: const Color(0xD9FFFFFF),
                              fontSize: widget.size * 0.055,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _write(widget.target),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: widget.size * 0.22,
                              height: 1.1,
                              letterSpacing: -2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Room ${_write(widget.current)}',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: const Color(0xD9FFFFFF),
                              fontSize: widget.size * 0.055,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThermoPainter extends CustomPainter {
  _ThermoPainter({
    required this.target,
    required this.now,
    required this.held,
    required this.face,
    required this.sweep,
  });

  final double target;
  final double now;
  final double held;
  final Color face;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas
      ..drawCircle(
        c,
        r * 0.985,
        Paint()..color = Color.lerp(face, Colors.black, 0.3)!,
      )
      ..drawCircle(c, r * (0.945 + 0.012 * held), Paint()..color = face);
    final from = math.pi * 1.5 - sweep / 2;
    const n = 100;
    final low = math.min(target, now);
    final high = math.max(target, now);
    final line = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i <= n; i++) {
      final v = i / n;
      final a = from + sweep * v;
      // Marks swell close to the target, like something passing beneath them.
      final near = math.exp(-math.pow((v - target) / 0.025, 2));
      final within = v >= low - 0.002 && v <= high + 0.002;
      final len = r * (0.085 + 0.07 * near + 0.02 * held * near);
      canvas.drawLine(
        c + Offset.fromDirection(a, r * 0.86),
        c + Offset.fromDirection(a, r * 0.86 - len),
        line
          ..strokeWidth = r * (0.012 + 0.016 * near)
          ..color = Colors.white.withValues(
            alpha: math.max(within ? 0.95 : 0.32, near.clamp(0, 1)),
          ),
      );
    }
    // The room is a dot inside the ring.
    canvas.drawCircle(
      c + Offset.fromDirection(from + sweep * now, r * 0.685),
      r * 0.022,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ThermoPainter old) => true;
}
