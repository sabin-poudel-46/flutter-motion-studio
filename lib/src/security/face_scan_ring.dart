import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Ring of marks that fills as someone turns their head to be enrolled.
///
/// Visual feedback only: your face-recognition code says which directions
/// have been captured, and whether enrolment succeeded.
class FaceScanRing extends StatefulWidget {
  /// Creates a scan ring.
  const FaceScanRing({
    super.key,
    required this.captured,
    required this.child,
    this.complete = false,
    this.size = 270,
    this.ticks = 72,
    this.color = const Color(0xFF16875A),
    this.trackColor,
    this.duration = const Duration(milliseconds: 900),
    this.onCompleted,
    this.semanticLabel = 'Face scan',
  });

  /// Whether each direction has been captured, clockwise from the top. Any
  /// number of directions works; eight is usual.
  final List<bool> captured;

  /// Camera preview, clipped to a circle.
  final Widget child;

  /// Whether your code has confirmed the scan. Closes the ring.
  final bool complete;

  /// Diameter.
  final double size;

  /// Number of marks.
  final int ticks;

  /// Colour of captured marks.
  final Color color;

  /// Colour of marks still open.
  final Color? trackColor;

  /// Length of the closing movement.
  final Duration duration;

  /// Called when the ring has closed.
  final VoidCallback? onCompleted;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<FaceScanRing> createState() => _FaceScanRingState();
}

class _FaceScanRingState extends State<FaceScanRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _close =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        value: widget.complete ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) Motion.report(widget.onCompleted);
      });

  @override
  void didUpdateWidget(FaceScanRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _close.duration = widget.duration;
    if (oldWidget.complete != widget.complete) {
      Motion.drive(context, _close, widget.complete ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _close.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = widget.captured.length;
    final done = widget.captured.where((c) => c).length;
    // Marks take the state of the direction they point in.
    final goal = [
      for (var i = 0; i < widget.ticks; i++)
        n > 0 && widget.captured[(i / widget.ticks * n).round() % n]
            ? 1.0
            : 0.0,
    ];
    return Semantics(
      label: widget.semanticLabel,
      value: widget.complete ? 'Complete' : '$done of $n directions',
      liveRegion: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: ValuesBuilder(
          values: goal,
          duration: const Duration(milliseconds: 420),
          curve: const SpringCurve(damping: 0.5),
          builder: (context, on) => AnimatedBuilder(
            animation: _close,
            child: ExcludeSemantics(child: widget.child),
            builder: (context, child) {
              final t = _close.value;
              final press = math.sin(math.min(1, t * 1.6) * math.pi) * 0.04;
              return CustomPaint(
                painter: _RingPainter(
                  on: on,
                  close: t,
                  color: widget.color,
                  track:
                      widget.trackColor ??
                      scheme.onSurface.withValues(alpha: 0.24),
                ),
                child: Center(
                  child: Transform.scale(
                    scale: 1 - press,
                    child: SizedBox.square(
                      dimension: widget.size * 0.74,
                      child: ClipOval(child: child),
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

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.on,
    required this.close,
    required this.color,
    required this.track,
  });
  final List<double> on;
  final double close;
  final Color color;
  final Color track;

  static Color _fade(Color c, double by) => c.withValues(alpha: c.a * by);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final n = on.length;
    final gather = const Interval(
      0,
      0.45,
      curve: Curves.easeInOutCubic,
    ).transform(close);
    final line = Paint()..strokeCap = StrokeCap.round;
    // Marks shrink onto the ring that is about to replace them.
    final rest = r * 0.86;
    final whole = const Interval(0.3, 0.6).transform(close);
    for (var i = 0; i < n && whole < 1; i++) {
      final a = i / n * math.pi * 2 - math.pi / 2;
      final v = on[i];
      final outer = rest + r * (0.035 + 0.09 * v) * (1 - gather);
      final inner = rest - r * 0.03 * (1 - gather);
      canvas.drawLine(
        c + Offset.fromDirection(a, inner),
        c + Offset.fromDirection(a, outer + 0.01),
        line
          ..strokeWidth = 2.6 + 0.8 * v.clamp(0, 1) + 1.5 * gather
          ..color = _fade(Color.lerp(track, color, v.clamp(0, 1))!, 1 - whole),
      );
    }
    if (close <= 0.3) return;
    final swell = const Interval(
      0.35,
      1,
      curve: SpringCurve(damping: 0.45),
    ).transform(close);
    canvas.drawCircle(
      c,
      rest + r * 0.03 * swell,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 + 1.5 * swell
        ..color = color.withValues(alpha: whole),
    );
    // A small seal on the rim, so success is not told by colour alone.
    final at = c + Offset.fromDirection(math.pi * 0.25, rest);
    canvas.drawCircle(at, 20 * math.max(0, swell), Paint()..color = color);
    final tick = const Interval(
      0.65,
      1,
      curve: Curves.easeOut,
    ).transform(close);
    if (tick <= 0) return;
    final mark = Path()
      ..moveTo(at.dx - 8, at.dy + 0.5)
      ..lineTo(at.dx - 2, at.dy + 6.5)
      ..lineTo(at.dx + 8.5, at.dy - 6);
    final m = mark.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * tick),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}
