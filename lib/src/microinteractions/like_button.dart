import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Heart that inflates out of an expanding ring and throws off confetti dots.
class LikeButton extends StatefulWidget {
  /// Creates a like button.
  const LikeButton({
    super.key,
    required this.liked,
    required this.onChanged,
    this.size = 40,
    this.color = const Color(0xFFF0385C),
    this.idleColor,
    this.burstColors = const [
      Color(0xFFF0385C),
      Color(0xFFFFB02E),
      Color(0xFF5AA9E6),
      Color(0xFF7D6BF2),
    ],
    this.duration = const Duration(milliseconds: 950),
    this.semanticLabel = 'Like',
  });

  /// Whether the heart is filled.
  final bool liked;

  /// Called with the requested state.
  final ValueChanged<bool> onChanged;

  /// Heart size.
  final double size;

  /// Filled colour.
  final Color color;

  /// Outline colour. Defaults to the secondary text colour.
  final Color? idleColor;

  /// Colours of the burst dots.
  final List<Color> burstColors;

  /// Length of the liking sequence.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: const Duration(milliseconds: 180),
    value: widget.liked ? 1 : 0,
  );

  @override
  void didUpdateWidget(LikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.liked == widget.liked) return;
    if (widget.liked) {
      Motion.play(context, _controller);
    } else {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: widget.liked,
    label: widget.semanticLabel,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onChanged(!widget.liked),
      child: SizedBox.square(
        dimension: math.max(48, widget.size * 1.2),
        child: Center(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _HeartPainter(
                _controller,
                widget.color,
                widget.idleColor ??
                    Theme.of(context).colorScheme.onSurfaceVariant,
                widget.burstColors,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HeartPainter extends CustomPainter {
  _HeartPainter(this.progress, this.color, this.idle, this.burst)
    : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final Color idle;
  final List<Color> burst;

  static Path _heart(double s) => Path()
    ..moveTo(0, s * 0.42)
    ..cubicTo(-s * 0.62, s * 0.02, -s * 0.5, -s * 0.42, -s * 0.23, -s * 0.42)
    ..cubicTo(-s * 0.1, -s * 0.42, -s * 0.02, -s * 0.33, 0, -s * 0.25)
    ..cubicTo(s * 0.02, -s * 0.33, s * 0.1, -s * 0.42, s * 0.23, -s * 0.42)
    ..cubicTo(s * 0.5, -s * 0.42, s * 0.62, s * 0.02, 0, s * 0.42)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final s = size.shortestSide;
    canvas.translate(size.width / 2, size.height / 2);

    final outline = 1 - const Interval(0, 0.12).transform(t);
    if (outline > 0) {
      canvas
        ..save()
        ..scale(0.6 + 0.4 * outline)
        ..drawPath(
          _heart(s),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.075
            ..strokeJoin = StrokeJoin.round
            ..color = idle.withValues(alpha: idle.a * outline),
        )
        ..restore();
    }
    if (t == 0) return;

    // A disc grows, then hollows into a ring and vanishes.
    final grow = const Interval(
      0,
      0.3,
      curve: Curves.easeOutCubic,
    ).transform(t);
    final hollow = const Interval(
      0.12,
      0.42,
      curve: Curves.easeOut,
    ).transform(t);
    if (hollow < 1) {
      final outer = s * 0.68 * grow;
      final width = outer * (1 - hollow);
      canvas.drawCircle(
        Offset.zero,
        outer - width / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = Color.lerp(color, burst[1 % burst.length], hollow)!,
      );
    }

    final fly = const Interval(
      0.22,
      0.95,
      curve: Curves.easeOutCubic,
    ).transform(t);
    if (fly > 0 && fly < 1) {
      final fade = 1 - const Interval(0.55, 1).transform(fly);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 - math.pi / 2;
        for (final (spread, reach, radius, c) in [
          (0.0, 1.02, 0.055, i),
          (0.24, 0.84, 0.035, i + 1),
        ]) {
          canvas.drawCircle(
            Offset.fromDirection(a + spread, s * (0.5 + (reach - 0.5) * fly)),
            s * radius * fade,
            Paint()..color = burst[c % burst.length],
          );
        }
      }
    }

    final fill = const Interval(
      0.16,
      0.9,
      curve: SpringCurve(damping: 0.42),
    ).transform(t);
    if (fill > 0) {
      canvas
        ..scale(fill)
        ..drawPath(_heart(s), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_HeartPainter old) =>
      old.color != color || old.idle != idle || old.burst != burst;
}
