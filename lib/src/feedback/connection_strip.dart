import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A strip that slides in when the connection breaks and shows it being joined
/// again before it leaves.
class ConnectionStrip extends StatefulWidget {
  /// Creates a connection strip.
  const ConnectionStrip({
    super.key,
    required this.online,
    this.offlineLabel = 'You’re offline',
    this.onlineLabel = 'Back online',
    this.height = 48,
    this.offlineColor = const Color(0xFF3A3F4B),
    this.onlineColor = const Color(0xFF1F7A53),
    this.textColor = Colors.white,
    this.linger = const Duration(milliseconds: 1500),
    this.onHidden,
  });

  /// Whether there is a connection.
  final bool online;

  /// Text while offline.
  final String offlineLabel;

  /// Text when the connection is back.
  final String onlineLabel;

  /// Height at normal text size.
  final double height;

  /// Colour while offline.
  final Color offlineColor;

  /// Colour when the connection is back.
  final Color onlineColor;

  /// Colour of text and cable.
  final Color textColor;

  /// Time the good news stays.
  final Duration linger;

  /// Called when the strip has gone.
  final VoidCallback? onHidden;

  @override
  State<ConnectionStrip> createState() => _ConnectionStripState();
}

class _ConnectionStripState extends State<ConnectionStrip>
    with TickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.online ? 0 : 1,
  );
  // 0 is a broken cable, 1 a joined one.
  late final AnimationController _join = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: widget.online ? 1 : 0,
  );
  late final AnimationController _wait;

  @override
  void initState() {
    super.initState();
    _wait =
        AnimationController(
          vsync: this,
          duration: widget.linger,
          // Time to read, not movement: reduced motion does not shorten it.
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((s) {
          if (s.isCompleted && widget.online && mounted) _leave();
        });
  }

  void _leave() {
    if (Motion.reduced(context)) {
      _show.value = 0;
      widget.onHidden?.call();
      return;
    }
    _show.reverse().whenComplete(() {
      if (mounted && _show.isDismissed) widget.onHidden?.call();
    });
  }

  @override
  void didUpdateWidget(ConnectionStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _wait.duration = widget.linger;
    if (oldWidget.online == widget.online) return;
    if (widget.online) {
      Motion.drive(context, _join, 1);
      _wait.forward(from: 0);
    } else {
      _wait.stop();
      // Arrives whole and breaks in front of you.
      Motion.drive(context, _join, 0);
      Motion.drive(context, _show, 1);
    }
  }

  @override
  void dispose() {
    _show.dispose();
    _join.dispose();
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h =
        widget.height *
        math.max(1, MediaQuery.textScalerOf(context).scale(14) / 14);
    return AnimatedBuilder(
      animation: Listenable.merge([_show, _join]),
      builder: (context, _) {
        final show = MotionCurves.enter.transform(_show.value);
        if (show == 0) return const SizedBox(width: double.infinity);
        final label = widget.online ? widget.onlineLabel : widget.offlineLabel;
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: show,
            // Built afresh for each interruption, so it starts out offline.
            child: AnimatedContainer(
              duration: Motion.duration(
                context,
                const Duration(milliseconds: 520),
              ),
              curve: const Interval(0.45, 1, curve: Curves.easeOut),
              height: h,
              width: double.infinity,
              color: widget.online ? widget.onlineColor : widget.offlineColor,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: widget.textColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  CustomPaint(
                    size: Size(86, h),
                    painter: _CablePainter(
                      _join.value,
                      widget.textColor,
                      joining: widget.online,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Plug and socket on a cable.
class _CablePainter extends CustomPainter {
  _CablePainter(this.t, this.color, {required this.joining});
  final double t;
  final Color color;
  final bool joining;

  @override
  void paint(Canvas canvas, Size size) {
    final join = MotionCurves.move.transform((t / 0.62).clamp(0, 1));
    final spark = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final c = size.center(Offset.zero);
    final gap = 11 * (1 - join);
    final droop = 6 * (1 - join);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    void half(double side) {
      canvas
        ..save()
        ..translate(c.dx + side * gap, c.dy + droop * 0.4)
        ..scale(side, 1)
        ..rotate((1 - join) * 0.2);
      final head = RRect.fromRectAndCorners(
        const Rect.fromLTRB(1.5, -7, 12, 7),
        topRight: const Radius.circular(6),
        bottomRight: const Radius.circular(6),
        topLeft: const Radius.circular(1.5),
        bottomLeft: const Radius.circular(1.5),
      );
      canvas.drawRRect(head, fill);
      if (side < 0) {
        // Pins, hidden in the socket once joined.
        for (final y in [-3.4, 3.4]) {
          canvas.drawLine(Offset(0, y), Offset(-5 * (1 - join), y), pen);
        }
      }
      canvas
        ..drawPath(
          Path()
            ..moveTo(12, 0)
            ..cubicTo(20, 0, 22, droop * 1.6, c.dx - gap, droop * 0.8),
          pen,
        )
        ..restore();
    }

    half(-1);
    half(1);
    if (joining && spark > 0 && spark < 1) {
      for (final a in [-2.2, -1.57, -0.94, 0.94, 1.57, 2.2]) {
        final way = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(
          c + way * (9 + 5 * spark),
          c + way * (11 + 9 * spark),
          Paint()
            ..color = color.withValues(alpha: 1 - spark)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CablePainter old) => old.t != t || old.color != color;
}
