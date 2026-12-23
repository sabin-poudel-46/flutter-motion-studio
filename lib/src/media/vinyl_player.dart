import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A record that slides from its sleeve, spins up and meets the needle.
class VinylPlayer extends StatefulWidget {
  /// Creates a record player.
  const VinylPlayer({
    super.key,
    required this.playing,
    required this.cover,
    this.onTap,
    this.size = 180,
    this.slide = 0.52,
    this.speed = 33.3,
    this.recordColor = const Color(0xFF14141A),
    this.armColor = const Color(0xFFD9D4CC),
    this.showArm = true,
    this.duration = const Duration(milliseconds: 900),
    this.semanticLabel = 'Record player',
  });

  /// Whether the record is turning.
  final bool playing;

  /// Album artwork, used for the sleeve and the label.
  final Widget cover;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Side of the sleeve. The whole widget is wider.
  final double size;

  /// How far the record comes out, as a share of its size.
  final double slide;

  /// Turns per minute at full speed.
  final double speed;

  /// Vinyl colour.
  final Color recordColor;

  /// Tone arm colour.
  final Color armColor;

  /// Whether to show the tone arm.
  final bool showArm;

  /// Time to slide out and lower the needle.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<VinylPlayer> createState() => _VinylPlayerState();
}

class _VinylPlayerState extends State<VinylPlayer>
    with TickerProviderStateMixin {
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Ticker _motor;
  final ValueNotifier<double> _angle = ValueNotifier(0);
  double _rate = 0;
  Duration _last = Duration.zero;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _motor = createTicker(_turn);
  }

  void _turn(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    final full = widget.speed / 60 * math.pi * 2;
    final target = widget.playing ? full : 0.0;
    // A motor pulls hard; friction lets go slowly.
    final tau = widget.playing ? 0.35 : 0.28;
    _rate += (target - _rate) * (1 - math.exp(-dt / tau));
    _angle.value = (_angle.value + _rate * dt) % (math.pi * 2);
    if (!widget.playing && _rate < 0.02) {
      _rate = 0;
      _motor.stop();
    }
  }

  void _sync() {
    Motion.drive(context, _out, widget.playing ? 1 : 0);
    if (widget.playing && !_motor.isActive && !Motion.reduced(context)) {
      _last = Duration.zero;
      _motor.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.playing) _sync();
  }

  @override
  void didUpdateWidget(VinylPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _out.duration = widget.duration;
    if (oldWidget.playing != widget.playing) _sync();
  }

  @override
  void dispose() {
    _out.dispose();
    _motor.dispose();
    _angle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final disc = s * 0.94;
    final record = RepaintBoundary(
      child: SizedBox.square(
        dimension: disc,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _VinylPainter(widget.recordColor)),
            ),
            // Only the label shows the rotation; light on vinyl stays put.
            ValueListenableBuilder(
              valueListenable: _angle,
              child: ClipOval(
                child: SizedBox.square(
                  dimension: disc * 0.38,
                  child: widget.cover,
                ),
              ),
              builder: (context, angle, child) =>
                  Transform.rotate(angle: angle, child: child),
            ),
            Container(
              width: disc * 0.045,
              height: disc * 0.045,
              decoration: BoxDecoration(
                color: widget.recordColor,
                shape: BoxShape.circle,
                border: Border.all(color: widget.armColor, width: 1),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      value: widget.playing ? 'Playing' : 'Paused',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: s * (1 + widget.slide),
            height: s * 1.12,
            child: AnimatedBuilder(
              animation: _out,
              builder: (context, _) {
                final out = const Interval(
                  0,
                  0.6,
                  curve: MotionCurves.move,
                ).transform(_out.value);
                final arm = const Interval(
                  0.5,
                  1,
                  curve: Curves.easeInOutCubic,
                ).transform(_out.value);
                // The pair stays centred as it opens.
                final left = s * widget.slide / 2 * (1 - out);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: left + (s - disc) / 2 + s * widget.slide * out,
                      top: s * 0.12 + (s - disc) / 2,
                      child: record,
                    ),
                    Positioned(
                      left: left,
                      top: s * 0.12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(s * 0.045),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: 0.15 + 0.3 * out,
                              ),
                              blurRadius: 18,
                              offset: Offset(6 * out, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(s * 0.045),
                          child: SizedBox.square(
                            dimension: s,
                            child: widget.cover,
                          ),
                        ),
                      ),
                    ),
                    if (widget.showArm)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _ArmPainter(
                              t: arm,
                              shown: out,
                              center: Offset(
                                s / 2 + s * widget.slide,
                                s * 0.12 + s / 2,
                              ),
                              radius: disc / 2,
                              color: widget.armColor,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylPainter extends CustomPainter {
  _VinylPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = color);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var i = 0; i < 22; i++) {
      final gap = i % 7 == 6;
      canvas.drawCircle(
        c,
        r * (0.96 - i * 0.024),
        groove..color = Colors.white.withValues(alpha: gap ? 0.16 : 0.06),
      );
    }
    final sheen = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = SweepGradient(
          transform: const GradientRotation(-0.5),
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.2),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.08, 0.17, 0.5, 0.58, 0.67, 1],
        ).createShader(sheen),
    );
  }

  @override
  bool shouldRepaint(_VinylPainter old) => old.color != color;
}

class _ArmPainter extends CustomPainter {
  _ArmPainter({
    required this.t,
    required this.shown,
    required this.center,
    required this.radius,
    required this.color,
  });

  final double t;
  final double shown;
  final Offset center;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown <= 0) return;
    final fade = color.withValues(alpha: shown);
    final pivot = Offset(center.dx + radius * 0.86, center.dy - radius * 1.02);
    // Angles to a parked position beside the disc and to the outer groove.
    final play = center + Offset(radius * 0.5, radius * 0.5);
    final length = (play - pivot).distance;
    final on = (play - pivot).direction;
    final angle = on - 0.42 * (1 - t);
    final elbow = pivot + Offset.fromDirection(angle - 0.06, length * 0.76);
    final tip = pivot + Offset.fromDirection(angle, length);
    // Lifted while it travels: the shadow closes in as the needle lands.
    final lift =
        7.0 * (1 - Interval(0.7, 1, curve: Curves.easeIn).transform(t)) + 1.5;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(tip.dx, tip.dy);
    canvas
      ..drawPath(
        path.shift(Offset(lift * 0.6, lift)),
        line
          ..strokeWidth = 4
          ..color = Colors.black.withValues(alpha: 0.28 * shown),
      )
      ..drawCircle(
        pivot,
        radius * 0.11,
        Paint()
          ..color = Color.lerp(
            color,
            Colors.black,
            0.35,
          )!.withValues(alpha: shown),
      )
      ..drawPath(
        path,
        line
          ..strokeWidth = 4
          ..color = fade,
      )
      ..drawLine(elbow + (tip - elbow) * 0.35, tip, line..strokeWidth = 9)
      ..drawCircle(pivot, radius * 0.055, Paint()..color = fade);
  }

  @override
  bool shouldRepaint(_ArmPainter old) =>
      old.t != t || old.shown != shown || old.color != color;
}
