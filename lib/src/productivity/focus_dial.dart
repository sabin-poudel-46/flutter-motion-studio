import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Kitchen-style timer: wind it to a time, let go and it runs back to zero.
class FocusDial extends StatefulWidget {
  /// Creates a timer dial.
  const FocusDial({
    super.key,
    required this.minutes,
    required this.onChanged,
    required this.running,
    this.onFinished,
    this.maximum = 60,
    this.size = 260,
    this.color,
    this.backgroundColor,
    this.minute = const Duration(minutes: 1),
    this.semanticLabel = 'Focus timer',
  });

  /// Minutes set. The dial starts from here.
  final int minutes;

  /// Called while the dial is wound, in whole minutes.
  final ValueChanged<int> onChanged;

  /// Whether time is running. Stopping keeps the time that is left.
  final bool running;

  /// Called when it reaches zero.
  final VoidCallback? onFinished;

  /// Minutes in one turn.
  final int maximum;

  /// Diameter.
  final double size;

  /// Colour of the remaining time. Defaults to primary.
  final Color? color;

  /// Face colour. Defaults to surface.
  final Color? backgroundColor;

  /// Length of a minute. Shorten it for demos and tests.
  final Duration minute;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<FocusDial> createState() => _FocusDialState();
}

class _FocusDialState extends State<FocusDial> with TickerProviderStateMixin {
  // Minutes left. Runs in real time, so it needs no separate clock.
  late final AnimationController _left = AnimationController.unbounded(
    vsync: this,
    value: widget.minutes.toDouble(),
  );
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _winding = false;
  double _angle = 0;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    if (widget.running) _start();
  }

  void _start() {
    final left = _left.value;
    if (left <= 0) return;
    final run = ++_run;
    _left
        .animateTo(0, duration: widget.minute * left, curve: Curves.linear)
        .whenCompleteOrCancel(() {
          if (!mounted || run != _run || _left.value > 0) return;
          Motion.play(context, _ring);
          widget.onFinished?.call();
        });
  }

  @override
  void didUpdateWidget(FocusDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minutes != widget.minutes && !_winding) {
      _run++;
      if (Motion.reduced(context)) {
        _left.value = widget.minutes.toDouble();
      } else {
        _left.animateWith(
          SpringSimulation(
            MotionSprings.smooth,
            _left.value,
            widget.minutes.toDouble(),
            0,
            snapToEnd: true,
          ),
        );
      }
    }
    if (oldWidget.running != widget.running) {
      if (widget.running) {
        // A new time was given in the same update: start from it.
        if (oldWidget.minutes != widget.minutes) {
          _left.value = widget.minutes.toDouble();
        }
        _start();
      } else {
        _run++;
        _left.stop();
      }
    }
  }

  void _grab(Offset p) {
    _run++;
    _left.stop();
    _winding = true;
    _angle = (p - Offset(widget.size / 2, widget.size / 2)).direction;
    _wound = _left.value;
  }

  double _wound = 0;

  void _wind(Offset p) {
    final a = (p - Offset(widget.size / 2, widget.size / 2)).direction;
    var turn = a - _angle;
    // Across the seam the short way round is always meant.
    if (turn > math.pi) turn -= math.pi * 2;
    if (turn < -math.pi) turn += math.pi * 2;
    _angle = a;
    _wound = (_wound + turn / (math.pi * 2) * widget.maximum).clamp(
      0.0,
      widget.maximum.toDouble(),
    );
    _left.value = _wound;
    final whole = _wound.round();
    if (whole != widget.minutes) widget.onChanged(whole);
  }

  void _letGo() {
    if (!_winding) return;
    _winding = false;
    // Falls into the nearest notch, then runs again if it was running.
    final whole = _wound.roundToDouble();
    if (Motion.reduced(context)) {
      _left.value = whole;
      if (widget.running) _start();
      return;
    }
    final run = ++_run;
    _left
        .animateTo(
          whole,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
        )
        .whenCompleteOrCancel(() {
          if (mounted && run == _run && widget.running) _start();
        });
  }

  @override
  void dispose() {
    _left.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    void nudge(int by) =>
        widget.onChanged((widget.minutes + by).clamp(0, widget.maximum));
    final style = DefaultTextStyle.of(context).style;
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: '${widget.minutes} minutes',
      increasedValue: '${math.min(widget.maximum, widget.minutes + 1)} minutes',
      decreasedValue: '${math.max(0, widget.minutes - 1)} minutes',
      onIncrease: () => nudge(1),
      onDecrease: () => nudge(-1),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _grab(d.localPosition),
        onPanUpdate: (d) => _wind(d.localPosition),
        onPanEnd: (_) => _letGo(),
        onPanCancel: _letGo,
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_left, _ring]),
            builder: (context, _) {
              final left = math.max(0.0, _left.value);
              final seconds = (left * 60 - 0.001).ceil();
              return CustomPaint(
                painter: _DialPainter(
                  left: left,
                  maximum: widget.maximum,
                  ring: _ring.isAnimating ? _ring.value : 0,
                  color: widget.color ?? scheme.primary,
                  face: widget.backgroundColor ?? scheme.surface,
                  ink: scheme.onSurface,
                  style: style,
                ),
                child: Center(
                  child: Container(
                    width: widget.size * 0.42,
                    height: widget.size * 0.42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.backgroundColor ?? scheme.surface,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 16,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Text(
                      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: widget.size * 0.115,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.left,
    required this.maximum,
    required this.ring,
    required this.color,
    required this.face,
    required this.ink,
    required this.style,
  });

  final double left;
  final int maximum;
  final double ring;
  final Color color;
  final Color face;
  final Color ink;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.translate(c.dx, c.dy);
    if (ring > 0) {
      // The bell: a short, dying shiver.
      canvas.rotate(math.sin(ring * math.pi * 14) * 0.05 * (1 - ring));
    }
    canvas.drawCircle(Offset.zero, r, Paint()..color = face);
    final sweep = left / maximum * math.pi * 2;
    final disc = r * 0.7;
    canvas.drawCircle(
      Offset.zero,
      disc,
      Paint()..color = color.withValues(alpha: 0.13),
    );
    if (sweep > 0.0005) {
      final wedge = Path();
      if (sweep >= math.pi * 2 - 0.0005) {
        wedge.addOval(Rect.fromCircle(center: Offset.zero, radius: disc));
      } else {
        wedge
          ..moveTo(0, 0)
          ..arcTo(
            Rect.fromCircle(center: Offset.zero, radius: disc),
            -math.pi / 2,
            sweep,
            false,
          )
          ..close();
      }
      canvas.drawPath(wedge, Paint()..color = color);
    }
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var m = 0; m < maximum; m++) {
      final major = m % 5 == 0;
      if (m % 15 == 0) continue;
      final a = m / maximum * math.pi * 2 - math.pi / 2;
      canvas.drawLine(
        Offset.fromDirection(a, r * (major ? 0.79 : 0.82)),
        Offset.fromDirection(a, r * 0.88),
        tick
          ..strokeWidth = major ? 2.4 : 1.3
          ..color = ink.withValues(alpha: major ? 0.7 : 0.3),
      );
    }
    for (var m = 0; m < maximum; m += 15) {
      final a = m / maximum * math.pi * 2 - math.pi / 2;
      final p = TextPainter(
        text: TextSpan(
          text: '$m',
          style: style.copyWith(
            fontSize: r * 0.12,
            height: 1,
            letterSpacing: 0,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p
        ..paint(
          canvas,
          Offset.fromDirection(a, r * 0.85) - p.size.center(Offset.zero),
        )
        ..dispose();
    }
    // Pointer on the edge of the wedge, the part you grab.
    final a = sweep - math.pi / 2;
    canvas
      ..drawLine(
        Offset.fromDirection(a, r * 0.36),
        Offset.fromDirection(a, disc),
        Paint()
          ..strokeWidth = 4
          ..color = Color.lerp(color, Colors.black, 0.25)!,
      )
      ..drawCircle(
        Offset.fromDirection(a, disc),
        r * 0.075,
        Paint()..color = Color.lerp(color, Colors.black, 0.25)!,
      )
      ..drawCircle(
        Offset.fromDirection(a, disc),
        r * 0.035,
        Paint()..color = face,
      );
  }

  @override
  bool shouldRepaint(_DialPainter old) => true;
}
