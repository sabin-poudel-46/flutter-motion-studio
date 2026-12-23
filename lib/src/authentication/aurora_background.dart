import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/motion.dart';

/// Slow, seamless colour field for sign-in screens and headers.
///
/// Each colour is a radial gradient on a closed Lissajous path. No blur filter
/// is involved, so it stays cheap at full-screen sizes.
class AuroraBackground extends StatefulWidget {
  /// Creates an aurora behind [child].
  const AuroraBackground({
    super.key,
    this.colors = const [
      Color(0xFFFF7A59),
      Color(0xFFFFC46B),
      Color(0xFF5AA9E6),
      Color(0xFF7D6BF2),
    ],
    this.backgroundColor = const Color(0xFF1B1F3B),
    this.period = const Duration(seconds: 14),
    this.intensity = 0.85,
    this.child,
  });

  /// One drifting light per colour.
  final List<Color> colors;

  /// Colour behind the lights.
  final Color backgroundColor;

  /// Time for the pattern to return to its first frame.
  final Duration period;

  /// Peak opacity of each light.
  final double intensity;

  /// Foreground content.
  final Widget? child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.loop(context, _controller, rest: 0.2);
  }

  @override
  void didUpdateWidget(AuroraBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller
        ..duration = widget.period
        ..stop();
      Motion.loop(context, _controller, rest: 0.2);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _AuroraPainter(
              _controller,
              widget.colors,
              widget.backgroundColor,
              widget.intensity,
            ),
          ),
        ),
      ),
      ?widget.child,
    ],
  );
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.time, this.colors, this.background, this.intensity)
    : super(repaint: time);

  final Animation<double> time;
  final List<Color> colors;
  final Color background;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas
      ..clipRect(bounds)
      ..drawRect(bounds, Paint()..color = background);
    final t = time.value * math.pi * 2;
    for (final (i, color) in colors.indexed) {
      // Whole-number frequencies keep the loop seamless.
      final phase = i * math.pi * 2 / colors.length;
      final center = Offset(
        size.width * (0.5 + 0.42 * math.cos(t + phase)),
        size.height * (0.5 + 0.4 * math.sin(t * (1 + i % 2) + phase * 1.3)),
      );
      final radius = size.longestSide * (0.58 + 0.1 * math.sin(t * 2 + phase));
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: intensity),
              color.withValues(alpha: intensity * 0.4),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.colors != colors ||
      old.background != background ||
      old.intensity != intensity;
}
