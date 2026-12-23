import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Incoming message bubble that starts as typing dots and grows into the text.
class TypingBubble extends StatefulWidget {
  /// Creates a bubble. While [message] is null the other person is typing.
  const TypingBubble({
    super.key,
    this.message,
    this.color,
    this.dotColor,
    this.dotSize = 8,
    this.radius = 22,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    this.period = const Duration(milliseconds: 1200),
    this.duration = const Duration(milliseconds: 420),
    this.curve = MotionCurves.enter,
    this.alignRight = false,
    this.typingLabel = 'Typing',
  });

  /// The message, or null to show the dots.
  final Widget? message;

  /// Bubble colour. Defaults to surface.
  final Color? color;

  /// Dot colour. Defaults to a quiet text tone.
  final Color? dotColor;

  /// Diameter of a dot.
  final double dotSize;

  /// Corner radius.
  final double radius;

  /// Space around the content.
  final EdgeInsets padding;

  /// Time for the wave to pass through the dots.
  final Duration period;

  /// Time to grow into the message.
  final Duration duration;

  /// Easing of the growth.
  final Curve curve;

  /// Whether the tail points to the right, for the user's own messages.
  final bool alignRight;

  /// Accessibility label while typing.
  final String typingLabel;

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble>
    with TickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: widget.period,
  );
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  void _sync() {
    if (widget.message == null) {
      Motion.loop(context, _wave);
    } else {
      _wave.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_enter.isDismissed) Motion.play(context, _enter);
    _sync();
  }

  @override
  void didUpdateWidget(TypingBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    _wave.duration = widget.period;
    if ((oldWidget.message == null) != (widget.message == null)) _sync();
  }

  @override
  void dispose() {
    _wave.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = widget.message;
    final time = Motion.duration(context, widget.duration);
    final anchor = widget.alignRight
        ? Alignment.bottomRight
        : Alignment.bottomLeft;
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final t = const SpringCurve(damping: 0.62).transform(_enter.value);
        return Opacity(
          opacity: math.min(1, _enter.value * 5),
          child: Transform.scale(
            scale: 0.4 + 0.6 * t,
            alignment: anchor,
            child: child,
          ),
        );
      },
      child: CustomPaint(
        painter: _BubblePainter(
          widget.color ?? scheme.surface,
          widget.radius,
          right: widget.alignRight,
        ),
        child: MotionSize(
          duration: time,
          curve: widget.curve,
          alignment: anchor,
          child: Padding(
            padding: widget.padding,
            child: AnimatedSwitcher(
              duration: time,
              switchInCurve: const Interval(0.3, 1, curve: Curves.easeOut),
              switchOutCurve: const Interval(0.7, 1),
              layoutBuilder: (current, previous) => Stack(
                alignment: anchor,
                children: [
                  for (final p in previous)
                    Positioned(left: 0, bottom: 0, child: p),
                  ?current,
                ],
              ),
              child: message == null
                  ? Semantics(
                      key: const ValueKey('dots'),
                      label: widget.typingLabel,
                      child: CustomPaint(
                        size: Size(widget.dotSize * 5.2, widget.dotSize * 2.4),
                        painter: _DotsPainter(
                          _wave,
                          widget.dotColor ?? scheme.onSurfaceVariant,
                          widget.dotSize,
                        ),
                      ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('message'),
                      child: message,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.wave, this.color, this.dot) : super(repaint: wave);
  final Animation<double> wave;
  final Color color;
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      // Each dot rests for half of the cycle, so the wave has a beat.
      final phase = (wave.value - i * 0.13) % 1.0;
      final up = phase < 0.5 ? math.sin(phase * 2 * math.pi) : 0.0;
      canvas.drawCircle(
        Offset(
          dot / 2 + i * (size.width - dot) / 2,
          size.height - dot / 2 - up * (size.height - dot),
        ),
        dot / 2 * (0.88 + 0.16 * up),
        Paint()..color = color.withValues(alpha: color.a * (0.5 + 0.5 * up)),
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color || old.dot != dot;
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color, this.radius, {required this.right});
  final Color color;
  final double radius;
  final bool right;

  @override
  void paint(Canvas canvas, Size size) {
    if (right) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final w = size.width;
    final h = size.height;
    final r = math.min(radius, math.min(w, h) / 2);
    final corner = Radius.circular(r);
    // The tail flows out of the lower corner and curls back under it.
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: corner)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: corner)
      ..lineTo(r, h)
      ..quadraticBezierTo(r * 0.55, h, r * 0.38, h - r * 0.16)
      ..quadraticBezierTo(r * 0.05, h + 1, -r * 0.3, h)
      ..quadraticBezierTo(0, h - r * 0.28, 0, h - r * 0.72)
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: corner)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.color != color || old.radius != radius || old.right != right;
}
