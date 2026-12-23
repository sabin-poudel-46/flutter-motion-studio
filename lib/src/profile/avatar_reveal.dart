import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Entrance for a profile picture: a ring sweeps round it, then a badge lands.
class AvatarReveal extends StatefulWidget {
  /// Creates an animated avatar.
  const AvatarReveal({
    super.key,
    required this.child,
    this.size = 120,
    this.ringWidth = 4,
    this.ringGap = 5,
    this.ringColors = const [
      Color(0xFFFF7A59),
      Color(0xFFFFC46B),
      Color(0xFFE0529C),
      Color(0xFFFF7A59),
    ],
    this.badge,
    this.duration = const Duration(milliseconds: 1300),
    this.onCompleted,
  });

  /// The picture. It is clipped to a circle.
  final Widget child;

  /// Outer diameter, ring included.
  final double size;

  /// Ring thickness.
  final double ringWidth;

  /// Gap between ring and picture.
  final double ringGap;

  /// Sweep gradient of the ring. Repeat the first colour last for no seam.
  final List<Color> ringColors;

  /// Optional badge that pops in at the lower right.
  final Widget? badge;

  /// Length of the full entrance.
  final Duration duration;

  /// Called when the badge has landed.
  final VoidCallback? onCompleted;

  @override
  State<AvatarReveal> createState() => _AvatarRevealState();
}

class _AvatarRevealState extends State<AvatarReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status.isCompleted) Motion.report(widget.onCompleted);
        });
  late final Animation<double> _picture = _slot(0, 0.65, const SpringCurve());
  late final Animation<double> _ring = _slot(0.1, 0.72, MotionCurves.move);
  late final Animation<double> _badge = _slot(
    0.55,
    1,
    const SpringCurve(damping: 0.5),
  );

  Animation<double> _slot(double begin, double end, Curve curve) =>
      _controller.drive(CurveTween(curve: Interval(begin, end, curve: curve)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed) Motion.play(context, _controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = widget.ringWidth + widget.ringGap;
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _RingPainter(_ring, widget.ringWidth, widget.ringColors),
          ),
          Padding(
            padding: EdgeInsets.all(inset),
            child: FadeTransition(
              opacity: _controller.drive(
                CurveTween(curve: const Interval(0, 0.2)),
              ),
              child: ScaleTransition(
                scale: _picture.drive(Tween(begin: 0.4, end: 1)),
                child: ClipOval(child: widget.child),
              ),
            ),
          ),
          if (widget.badge != null)
            Align(
              alignment: const Alignment(0.86, 0.86),
              child: ScaleTransition(scale: _badge, child: widget.badge),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.width, this.colors)
    : super(repaint: progress);

  final Animation<double> progress;
  final double width;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0) return;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: colors,
        transform: GradientRotation(math.pi * (1.5 * t - 2)),
      ).createShader(rect);
    canvas.drawArc(
      rect,
      -math.pi / 2 + math.pi * 0.75 * t,
      math.pi * 2 * t,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.width != width || old.colors != colors;
}
