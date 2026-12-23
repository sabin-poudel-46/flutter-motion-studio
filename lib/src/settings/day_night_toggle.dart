import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Theme switch in which the sun sets and the moon takes its place.
class DayNightToggle extends StatefulWidget {
  /// Creates a theme switch.
  const DayNightToggle({
    super.key,
    required this.isNight,
    required this.onChanged,
    this.width = 148,
    this.duration = const Duration(milliseconds: 780),
    this.daySky = const [Color(0xFF6BB8F2), Color(0xFFB4DEFA)],
    this.nightSky = const [Color(0xFF141B3C), Color(0xFF35407A)],
    this.semanticLabel = 'Dark mode',
  });

  /// Whether night is showing.
  final bool isNight;

  /// Called with the requested value.
  final ValueChanged<bool> onChanged;

  /// Width. Height is 42% of it.
  final double width;

  /// Length of the transition.
  final Duration duration;

  /// Sky gradient by day, top to bottom.
  final List<Color> daySky;

  /// Sky gradient by night, top to bottom.
  final List<Color> nightSky;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<DayNightToggle> createState() => _DayNightToggleState();
}

class _DayNightToggleState extends State<DayNightToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.isNight ? 1 : 0,
  );

  @override
  void didUpdateWidget(DayNightToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.isNight == widget.isNight) return;
    if (Motion.reduced(context)) {
      _controller.value = widget.isNight ? 1 : 0;
    } else {
      widget.isNight ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: widget.isNight,
    label: widget.semanticLabel,
    child: GestureDetector(
      onTap: () => widget.onChanged(!widget.isNight),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.width, widget.width * 0.42),
          painter: _SkyPainter(_controller, widget.daySky, widget.nightSky),
        ),
      ),
    ),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.progress, this.day, this.night) : super(repaint: progress);

  final Animation<double> progress;
  final List<Color> day;
  final List<Color> night;

  static const _stars = [
    Offset(0.16, 0.28),
    Offset(0.28, 0.62),
    Offset(0.36, 0.24),
    Offset(0.46, 0.5),
    Offset(0.12, 0.7),
    Offset(0.52, 0.2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final raw = progress.value;
    final t = MotionCurves.move.transform(raw);
    final rect = Offset.zero & size;
    final h = size.height;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(h / 2)))
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(day.first, night.first, t)!,
              Color.lerp(day.last, night.last, t)!,
            ],
          ).createShader(rect),
      );

    for (final (i, star) in _stars.indexed) {
      final p = Interval(
        0.4 + i * 0.07,
        0.65 + i * 0.07,
        curve: const SpringCurve(damping: 0.5),
      ).transform(raw);
      if (p <= 0) continue;
      final c = Offset(star.dx * size.width, star.dy * h);
      final r = h * (i.isEven ? 0.055 : 0.035) * p;
      final path = Path()..moveTo(c.dx, c.dy - r);
      for (var k = 1; k <= 4; k++) {
        final a = -math.pi / 2 + k * math.pi / 2;
        final tip = c + Offset.fromDirection(a, r);
        path.quadraticBezierTo(c.dx, c.dy, tip.dx, tip.dy);
      }
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
    }

    // The disc dips along an arc as it crosses, as if passing the horizon.
    final pad = h * 0.13;
    final r = h / 2 - pad;
    final x = pad + r + (size.width - 2 * pad - 2 * r) * t;
    final center = Offset(x, h / 2 + math.sin(t * math.pi) * h * 0.16);
    for (var i = 3; i >= 1; i--) {
      canvas.drawCircle(
        center,
        r * (1 + 0.42 * i),
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.11 - 0.04 * t),
      );
    }

    // Clouds sink out of frame, each at its own rate.
    void clouds(double lag, double alpha, double dx) {
      final drop = Interval(0, 0.6 + lag, curve: Curves.easeIn).transform(raw);
      final paint = Paint()..color = Color.fromRGBO(255, 255, 255, alpha);
      final y = h * (0.96 + 0.9 * drop);
      for (final (cx, cr) in const [
        (0.4, 0.2),
        (0.52, 0.26),
        (0.66, 0.3),
        (0.82, 0.42),
        (0.98, 0.5),
      ]) {
        canvas.drawCircle(Offset(size.width * cx + dx, y), h * cr, paint);
      }
    }

    clouds(0.2, 0.45, -h * 0.12);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Color.lerp(
          const Color(0xFFFFC93C),
          const Color(0xFFE9ECF5),
          t,
        )!,
    );
    if (t > 0) {
      canvas
        ..save()
        ..clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: r)));
      final crater = Paint()
        ..color = const Color(0xFFBFC6DB).withValues(alpha: t);
      for (final (dx, dy, cr) in const [
        (-0.3, -0.25, 0.2),
        (0.28, 0.06, 0.28),
        (-0.18, 0.42, 0.16),
      ]) {
        // Craters roll in with the disc.
        final slide = (1 - t) * 1.6;
        canvas.drawCircle(center + Offset(dx - slide, dy) * r, r * cr, crater);
      }
      canvas.restore();
    }
    clouds(0, 0.95, 0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.day != day || old.night != night;
}
