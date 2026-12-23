import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Availability shown by [PresenceDot].
enum Presence {
  /// Solid disc with a pulse.
  online,

  /// Crescent.
  away,

  /// Disc with a bar.
  busy,

  /// Hollow ring.
  offline,
}

/// Status indicator that changes shape as well as colour.
///
/// Shape carries the meaning, so the four states stay distinguishable without
/// colour vision.
class PresenceDot extends StatefulWidget {
  /// Creates a presence indicator.
  const PresenceDot({
    super.key,
    required this.presence,
    this.size = 28,
    this.colors = const {
      Presence.online: Color(0xFF1FA971),
      Presence.away: Color(0xFFF0A020),
      Presence.busy: Color(0xFFE5484D),
      Presence.offline: Color(0xFF8A92A3),
    },
    this.duration = const Duration(milliseconds: 460),
    this.pulse = true,
    this.borderColor,
    this.borderWidth = 0,
  });

  /// Current status.
  final Presence presence;

  /// Diameter of the disc, excluding pulse and border.
  final double size;

  /// Colour per status.
  final Map<Presence, Color> colors;

  /// Time to morph between statuses.
  final Duration duration;

  /// Whether [Presence.online] emits a soft pulse.
  final bool pulse;

  /// Outline separating the dot from an avatar. Defaults to surface.
  final Color? borderColor;

  /// Outline thickness.
  final double borderWidth;

  @override
  State<PresenceDot> createState() => _PresenceDotState();
}

class _PresenceDotState extends State<PresenceDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  void _syncPulse() {
    if (widget.pulse && widget.presence == Presence.online) {
      Motion.loop(context, _pulse);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(PresenceDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.presence != widget.presence ||
        oldWidget.pulse != widget.pulse) {
      _syncPulse();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.presence;
    final time = Motion.duration(context, widget.duration);
    Widget tween(
      bool on,
      Widget Function(BuildContext context, double t) builder,
    ) => TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: time,
      curve: const SpringCurve(damping: 0.72),
      builder: (context, t, _) => builder(context, t),
    );

    return Semantics(
      label: p.name,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: widget.colors[p] ?? const Color(0xFF8A92A3)),
        duration: time,
        builder: (context, color, _) => tween(
          p == Presence.away,
          (context, moon) => tween(
            p == Presence.busy,
            (context, bar) => tween(
              p == Presence.offline,
              (context, hole) => CustomPaint(
                size: Size.square(widget.size),
                painter: _PresencePainter(
                  pulse: _pulse,
                  color: color!,
                  moon: moon,
                  bar: bar,
                  hole: hole,
                  border:
                      widget.borderColor ??
                      Theme.of(context).colorScheme.surface,
                  borderWidth: widget.borderWidth,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PresencePainter extends CustomPainter {
  _PresencePainter({
    required this.pulse,
    required this.color,
    required this.moon,
    required this.bar,
    required this.hole,
    required this.border,
    required this.borderWidth,
  }) : super(repaint: pulse);

  final Animation<double> pulse;
  final Color color;
  final double moon;
  final double bar;
  final double hole;
  final Color border;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final p = pulse.value;
    if (p > 0) {
      canvas.drawCircle(
        c,
        r * (1 + 0.95 * Curves.easeOut.transform(p)),
        Paint()..color = color.withValues(alpha: 0.38 * math.pow(1 - p, 1.5)),
      );
    }
    if (borderWidth > 0) {
      canvas.drawCircle(c, r + borderWidth, Paint()..color = border);
    }
    Path circle(Offset center, double radius) => Path()
      ..addOval(Rect.fromCircle(center: center, radius: math.max(0, radius)));

    var shape = circle(c, r);
    if (moon > 0.01) {
      // The bite slides in from the upper left.
      final bite = Offset.lerp(
        Offset(-r * 1.7, -r * 1.7),
        Offset(-r * 0.5, -r * 0.42),
        moon,
      )!;
      shape = Path.combine(
        PathOperation.difference,
        shape,
        circle(c + bite, r * 0.86),
      );
    }
    if (hole > 0.01) {
      shape = Path.combine(
        PathOperation.difference,
        shape,
        circle(c, r * 0.52 * hole),
      );
    }
    if (bar > 0.01) {
      final slot = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: r * 1.16 * bar, height: r * 0.4),
        Radius.circular(r * 0.2),
      );
      shape = Path.combine(
        PathOperation.difference,
        shape,
        Path()..addRRect(slot),
      );
    }
    canvas.drawPath(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PresencePainter old) =>
      old.color != color ||
      old.moon != moon ||
      old.bar != bar ||
      old.hole != hole ||
      old.border != border ||
      old.borderWidth != borderWidth;
}
