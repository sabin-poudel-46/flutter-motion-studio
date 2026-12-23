import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A hanging lamp with a cord. Pull it and the light comes on; the lamp swings
/// from the tug.
class PullLamp extends StatefulWidget {
  /// Creates a lamp.
  const PullLamp({
    super.key,
    required this.on,
    required this.onChanged,
    this.brightness = 1,
    this.shadeColor = const Color(0xFF1F6B57),
    this.lightColor = const Color(0xFFFFE3A0),
    this.cordColor,
    this.pullDistance = 34,
    this.swing = 1,
    this.child,
    this.semanticLabel = 'Lamp',
  });

  /// Whether the light is on.
  final bool on;

  /// Called with the new state when the cord clicks.
  final ValueChanged<bool> onChanged;

  /// Strength of the light, from 0 to 1.
  final double brightness;

  /// Colour of the shade.
  final Color shadeColor;

  /// Colour of the light.
  final Color lightColor;

  /// Colour of flex and cord. Defaults to a soft text tone.
  final Color? cordColor;

  /// How far the cord must be pulled to click.
  final double pullDistance;

  /// How much the lamp swings.
  final double swing;

  /// Content the light falls on. It is drawn behind the lamp.
  final Widget? child;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<PullLamp> createState() => _PullLampState();
}

class _PullLampState extends State<PullLamp>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  double _angle = 0;
  double _spin = 0;
  double _cordAngle = 0;
  double _cordSpin = 0;
  double _stretch = 0;
  double _recoil = 0;
  late double _light = widget.on ? 1 : 0;
  Offset? _pull;
  bool _clicked = false;
  double _owed = 0;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(PullLamp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on) {
      if (Motion.reduced(context)) {
        _light = widget.on ? 1 : 0;
        _frame.value++;
      } else {
        _wake();
      }
    }
  }

  void _wake() {
    if (_ticker.isActive || Motion.reduced(context)) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    _owed += ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    while (_owed >= 1 / 120) {
      _step(1 / 120);
      _owed -= 1 / 120;
    }
    final goal = widget.on ? 1.0 : 0.0;
    if (_pull == null &&
        _angle.abs() < 0.002 &&
        _spin.abs() < 0.01 &&
        _cordAngle.abs() < 0.002 &&
        _cordSpin.abs() < 0.01 &&
        _stretch.abs() < 0.1 &&
        _recoil.abs() < 2 &&
        (_light - goal).abs() < 0.004) {
      _angle = _spin = _cordAngle = _cordSpin = _stretch = _recoil = 0;
      _light = goal;
      _ticker.stop();
    }
    _frame.value++;
  }

  void _step(double dt) {
    final pull = _pull;
    // Lamp: a heavy pendulum. A sideways tug on the cord drags it along.
    final drag = pull == null ? 0.0 : -pull.dx * 0.012 * widget.swing;
    _spin += (-26 * _angle - 2.1 * _spin + drag * 26) * dt;
    _angle += _spin * dt;
    // Cord: a light pendulum hanging from the moving lamp.
    if (pull == null) {
      _cordSpin += (-90 * (_cordAngle + _angle * 0.4) - 3.4 * _cordSpin) * dt;
      _cordAngle += _cordSpin * dt;
      _recoil += (-900 * _stretch - 16 * _recoil) * dt;
      _stretch += _recoil * dt;
    }
    final goal = widget.on ? 1.0 : 0.0;
    // Filaments warm up faster than they cool.
    _light += (goal - _light) * (1 - math.exp(-dt * (widget.on ? 16 : 8)));
  }

  void _drag(Offset by) {
    final soft = Offset(by.dx, math.max(0, by.dy));
    final limit = widget.pullDistance;
    // Firm up to the click, then nearly rigid.
    final y = soft.dy < limit ? soft.dy : limit + (soft.dy - limit) * 0.12;
    setState(() {
      _pull = Offset(soft.dx.clamp(-46.0, 46.0), y);
      _stretch = y;
      _cordAngle = -math.atan2(_pull!.dx, 88 + y);
      _cordSpin = 0;
      _recoil = 0;
    });
    if (!_clicked && soft.dy >= limit) {
      _clicked = true;
      widget.onChanged(!widget.on);
    }
    _wake();
  }

  void _drop() {
    if (_pull == null) return;
    setState(() {
      // Letting go kicks the lamp a little.
      _spin += _stretch * 0.012 * widget.swing * (_pull!.dx < 0 ? 1 : -1);
      _pull = null;
      _clicked = false;
      if (Motion.reduced(context)) {
        _stretch = 0;
        _cordAngle = 0;
        _spin = 0;
      }
    });
    _wake();
  }

  Offset _start = Offset.zero;

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cord =
        widget.cordColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final scale = math.min(1.25, size.width / 320);
        final top = size.height * 0.34;
        return Stack(
          fit: StackFit.expand,
          children: [
            ?widget.child,
            RepaintBoundary(
              child: CustomPaint(
                painter: _LampPainter(_frame, this, widget, cord, top, scale),
              ),
            ),
            // The hand hold covers the lamp's cord with room to spare.
            Positioned(
              left: size.width / 2 - 10 * scale,
              top: top,
              width: 90 * scale,
              height: math.max(44, 165 * scale),
              child: Semantics(
                toggled: widget.on,
                label: widget.semanticLabel,
                onTap: () => widget.onChanged(!widget.on),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  // Measured from the touch, so no pull is lost to touch slop.
                  dragStartBehavior: DragStartBehavior.down,
                  onTap: () {
                    widget.onChanged(!widget.on);
                    _stretch = 14;
                    _spin -= 0.35 * widget.swing;
                    if (Motion.reduced(context)) _stretch = _spin = 0;
                    _wake();
                  },
                  onPanStart: (d) => _start = d.localPosition,
                  onPanUpdate: (d) => _drag(d.localPosition - _start),
                  onPanEnd: (_) => _drop(),
                  onPanCancel: _drop,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LampPainter extends CustomPainter {
  _LampPainter(
    Listenable frame,
    this.lamp,
    this.config,
    this.cord,
    this.top,
    this.scale,
  ) : super(repaint: frame);

  final _PullLampState lamp;
  final PullLamp config;
  final Color cord;
  final double top;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final light = lamp._light * config.brightness.clamp(0.0, 1.0);
    final line = Paint()
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round
      ..color = cord;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, 0)
      ..rotate(lamp._angle)
      ..drawLine(Offset.zero, Offset(0, top - 52 * scale), line)
      ..translate(0, top)
      ..scale(scale);

    if (light > 0.004) {
      final reach = size.height / scale + 60;
      final glow = Rect.fromCircle(center: Offset.zero, radius: reach);
      // Light leaves in a cone that spreads with distance and dies with it.
      canvas
        ..drawPath(
          Path()
            ..moveTo(-62, 0)
            ..lineTo(62, 0)
            ..lineTo(62 + reach * 0.42, reach)
            ..lineTo(-62 - reach * 0.42, reach)
            ..close(),
          Paint()
            ..shader = RadialGradient(
              colors: [
                config.lightColor.withValues(alpha: 0.62 * light),
                config.lightColor.withValues(alpha: 0.2 * light),
                config.lightColor.withValues(alpha: 0),
              ],
              stops: const [0, 0.45, 1],
            ).createShader(glow),
        )
        ..drawCircle(
          Offset.zero,
          120,
          Paint()
            ..shader = RadialGradient(
              colors: [
                config.lightColor.withValues(alpha: 0.42 * light),
                config.lightColor.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: 120)),
        );
    }

    // Cord behind the bulb, hanging from inside the shade.
    canvas
      ..save()
      ..translate(34, -6)
      ..rotate(lamp._cordAngle);
    final end = 92 + lamp._stretch / scale;
    canvas
      ..drawLine(
        Offset.zero,
        Offset(0, end),
        Paint()
          ..strokeWidth = 2
          ..color = cord,
      )
      ..drawCircle(Offset(0, end + 6), 8, Paint()..color = config.shadeColor)
      ..drawCircle(
        Offset(-2.4, end + 3.6),
        2.2,
        Paint()..color = Colors.white.withValues(alpha: 0.5),
      )
      ..restore()
      ..drawCircle(
        const Offset(0, 2),
        17,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFB9BEC6),
            Color.lerp(config.lightColor, Colors.white, 0.6),
            light,
          )!,
      );
    final shade = Path()
      ..moveTo(-16, -54)
      ..quadraticBezierTo(0, -60, 16, -54)
      ..cubicTo(26, -34, 58, -30, 70, 4)
      ..quadraticBezierTo(0, 14, -70, 4)
      ..cubicTo(-58, -30, -26, -34, -16, -54)
      ..close();
    canvas
      ..drawPath(shade, Paint()..color = config.shadeColor)
      ..drawPath(
        Path()
          ..moveTo(-70, 4)
          ..quadraticBezierTo(0, 14, 70, 4)
          ..quadraticBezierTo(0, 5, -70, 4)
          ..close(),
        Paint()
          ..color = Color.lerp(
            Color.lerp(config.shadeColor, Colors.black, 0.4),
            config.lightColor,
            light,
          )!,
      )
      ..drawPath(
        Path()
          ..moveTo(-12, -48)
          ..cubicTo(-20, -30, -44, -26, -56, -6)
          ..quadraticBezierTo(-44, -20, -12, -34)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.16),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LampPainter old) => true;
}
