import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Progress of a sent message.
enum DeliveryStatus {
  /// Waiting for the network.
  sending,

  /// Accepted by the server.
  sent,

  /// On the recipient's device.
  delivered,

  /// Opened by the recipient.
  read,

  /// Not sent.
  failed,
}

/// Message status that is drawn, not swapped: clock, tick, second tick, read.
class DeliveryTicks extends StatefulWidget {
  /// Creates a delivery indicator.
  const DeliveryTicks({
    super.key,
    required this.status,
    this.size = 20,
    this.strokeWidth,
    this.color,
    this.readColor,
    this.failedColor = const Color(0xFFD92D3A),
    this.duration = const Duration(milliseconds: 380),
    this.clockPeriod = const Duration(milliseconds: 1600),
  });

  /// Current status.
  final DeliveryStatus status;

  /// Height. The width is one and a half times this.
  final double size;

  /// Line thickness. Defaults to a tenth of the size.
  final double? strokeWidth;

  /// Colour until read.
  final Color? color;

  /// Colour once read. Defaults to primary.
  final Color? readColor;

  /// Colour when sending failed.
  final Color failedColor;

  /// Time of each step.
  final Duration duration;

  /// Time for the clock hand to go round.
  final Duration clockPeriod;

  @override
  State<DeliveryTicks> createState() => _DeliveryTicksState();
}

class _DeliveryTicksState extends State<DeliveryTicks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.clockPeriod,
  );

  void _sync() {
    if (widget.status == DeliveryStatus.sending) {
      Motion.loop(context, _clock, rest: 0.125);
    } else {
      _clock.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(DeliveryTicks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) _sync();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = widget.status;
    final failed = s == DeliveryStatus.failed;
    // Skipping steps takes longer but still draws every stroke.
    final stage = failed ? 0.0 : s.index.toDouble();
    final time = Motion.duration(context, widget.duration);
    return Semantics(
      label: s.name,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: stage),
        duration: time * math.max(1, stage),
        builder: (context, stage, _) => TweenAnimationBuilder<double>(
          tween: Tween(end: failed ? 1 : 0),
          duration: time,
          curve: failed ? const SpringCurve(damping: 0.45) : Curves.easeOut,
          builder: (context, alarm, _) => CustomPaint(
            size: Size(widget.size * 1.5, widget.size),
            painter: _TicksPainter(
              clock: _clock,
              stage: stage,
              alarm: alarm,
              stroke: widget.strokeWidth ?? widget.size * 0.105,
              color: widget.color ?? scheme.onSurfaceVariant,
              read: widget.readColor ?? scheme.primary,
              failed: widget.failedColor,
              paper: scheme.surface,
            ),
          ),
        ),
      ),
    );
  }
}

class _TicksPainter extends CustomPainter {
  _TicksPainter({
    required this.clock,
    required this.stage,
    required this.alarm,
    required this.stroke,
    required this.color,
    required this.read,
    required this.failed,
    required this.paper,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final double stage;
  final double alarm;
  final double stroke;
  final Color color;
  final Color read;
  final Color failed;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.height;
    double step(double from) =>
        MotionCurves.move.transform((stage - from).clamp(0.0, 1.0));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // The clock closes as the first tick is drawn over it.
    final open = (1 - step(0) * 2).clamp(0.0, 1.0) * (1 - alarm.clamp(0, 1));
    if (open > 0) {
      final c = Offset(u * 0.9, u * 0.5);
      final r = u * 0.33 * open;
      final a = clock.value * math.pi * 2 - math.pi / 2;
      pen.color = color.withValues(alpha: color.a * open);
      canvas
        ..drawCircle(c, r, pen)
        ..drawLine(c, c + Offset.fromDirection(a, r * 0.62), pen)
        ..drawLine(c, c + Offset.fromDirection(a / 12, r * 0.42), pen);
    }

    void tick(double dx, double t, double colored) {
      if (t <= 0) return;
      final path = Path()
        ..moveTo(u * 0.22 + dx, u * 0.52)
        ..lineTo(u * 0.44 + dx, u * 0.74)
        ..lineTo(u * 0.88 + dx, u * 0.26);
      final m = path.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * t),
        pen..color = Color.lerp(color, read, colored)!,
      );
    }

    // The first tick makes room for the second.
    final pair = step(1);
    final seen = stage - 2;
    tick(u * 0.18 * (1 - pair), step(0), (seen * 2).clamp(0, 1));
    tick(u * 0.38, pair, (seen * 2 - 1).clamp(0, 1));

    if (alarm > 0) {
      final c = Offset(u * 0.9, u * 0.5);
      canvas
        ..drawCircle(c, u * 0.4 * alarm, Paint()..color = failed)
        ..drawLine(
          c - Offset(0, u * 0.17 * alarm),
          c + Offset(0, u * 0.03 * alarm),
          pen..color = paper,
        )
        ..drawCircle(
          c + Offset(0, u * 0.18 * alarm),
          stroke * 0.62 * alarm,
          Paint()..color = paper,
        );
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) => true;
}
