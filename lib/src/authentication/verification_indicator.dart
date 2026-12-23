import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Phase displayed by [VerificationIndicator].
enum VerificationPhase {
  /// An empty track.
  idle,

  /// A travelling arc.
  loading,

  /// A drawn check mark.
  success,

  /// A drawn cross.
  failure,
}

/// A spinner that resolves into its own result.
///
/// The travelling arc closes into a ring, the ring fills, and the mark is
/// drawn, with no swap between separate widgets.
class VerificationIndicator extends StatefulWidget {
  /// Creates an indicator for [phase].
  const VerificationIndicator({
    super.key,
    required this.phase,
    this.size = 96,
    this.strokeWidth = 6,
    this.color,
    this.successColor = const Color(0xFF1C9A62),
    this.failureColor,
    this.duration = const Duration(milliseconds: 900),
    this.onResolved,
  });

  /// Current phase.
  final VerificationPhase phase;

  /// Diameter of the ring.
  final double size;

  /// Thickness of the ring and the mark.
  final double strokeWidth;

  /// Spinner colour. Defaults to primary.
  final Color? color;

  /// Colour of the success state.
  final Color successColor;

  /// Colour of the failure state. Defaults to the theme's error colour.
  final Color? failureColor;

  /// Time to resolve from spinner to mark.
  final Duration duration;

  /// Called when the mark has finished drawing.
  final VoidCallback? onResolved;

  @override
  State<VerificationIndicator> createState() => _VerificationIndicatorState();
}

class _VerificationIndicatorState extends State<VerificationIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _resolve =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status.isCompleted) Motion.report(widget.onResolved);
        });

  bool get _done =>
      widget.phase == VerificationPhase.success ||
      widget.phase == VerificationPhase.failure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.phase == VerificationPhase.loading) {
      Motion.loop(context, _spin, rest: 0.3);
    }
    if (_done && _resolve.isDismissed) _resolve.value = 1;
  }

  @override
  void didUpdateWidget(VerificationIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve.duration = widget.duration;
    if (oldWidget.phase == widget.phase) return;
    if (_done) {
      _spin.stop();
      Motion.play(context, _resolve);
    } else {
      _resolve.value = 0;
      if (widget.phase == VerificationPhase.loading) {
        Motion.loop(context, _spin, rest: 0.3);
      } else {
        _spin.stop();
      }
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _resolve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = widget.color ?? scheme.primary;
    return Semantics(
      liveRegion: true,
      label: switch (widget.phase) {
        VerificationPhase.idle => 'Not verified',
        VerificationPhase.loading => 'Verifying',
        VerificationPhase.success => 'Verified',
        VerificationPhase.failure => 'Verification failed',
      },
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _VerificationPainter(
            spin: _spin,
            resolve: _resolve,
            phase: widget.phase,
            stroke: widget.strokeWidth,
            track: scheme.onSurface.withValues(alpha: 0.1),
            base: base,
            result: widget.phase == VerificationPhase.failure
                ? widget.failureColor ?? scheme.error
                : widget.successColor,
          ),
        ),
      ),
    );
  }
}

class _VerificationPainter extends CustomPainter {
  _VerificationPainter({
    required this.spin,
    required this.resolve,
    required this.phase,
    required this.stroke,
    required this.track,
    required this.base,
    required this.result,
  }) : super(repaint: Listenable.merge([spin, resolve]));

  final Animation<double> spin;
  final Animation<double> resolve;
  final VerificationPhase phase;
  final double stroke;
  final Color track;
  final Color base;
  final Color result;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    final t = resolve.value;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(c, r, line..color = track);
    if (phase == VerificationPhase.idle) return;

    final s = spin.value;
    final start = s * math.pi * 4 - math.pi / 2;
    final sweep =
        math.pi * (0.35 + 0.95 * (0.5 - 0.5 * math.cos(s * math.pi * 2)));
    final close = const Interval(0, 0.38, curve: Curves.easeInOut).transform(t);
    final fill = const Interval(0.3, 0.58, curve: Curves.easeOut).transform(t);
    final mark = const Interval(
      0.48,
      0.88,
      curve: Curves.easeOutCubic,
    ).transform(t);
    final burst = const Interval(
      0.45,
      1,
      curve: Curves.easeOutCubic,
    ).transform(t);
    final color = Color.lerp(base, result, close)!;

    if (phase == VerificationPhase.success && burst > 0 && burst < 1) {
      final ray = Paint()
        ..color = result.withValues(alpha: 1 - burst)
        ..strokeWidth = stroke * 0.6 * (1 - burst * 0.5)
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 10; i++) {
        final dir = Offset.fromDirection(math.pi * 2 * i / 10 - math.pi / 2);
        canvas.drawLine(
          c + dir * r * (1.08 + 0.2 * burst),
          c + dir * r * (1.12 + 0.34 * math.sqrt(burst)),
          ray,
        );
      }
    }

    // A small swell as the fill lands.
    final swell = 1 + 0.07 * math.sin(fill * math.pi);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(swell)
      ..translate(-c.dx, -c.dy);
    if (fill > 0) {
      // The fill closes in from the ring, like an iris.
      canvas.drawCircle(
        c,
        r * (1 - fill / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * fill + 0.5
          ..color = color,
      );
    }
    canvas.drawArc(
      rect,
      start,
      sweep + (math.pi * 2 - sweep) * close,
      false,
      line..color = color,
    );

    if (mark > 0) {
      line
        ..color = Colors.white
        ..strokeWidth = stroke * 1.15;
      final u = size.shortestSide;
      Offset p(double x, double y) => c + Offset(x, y) * u;
      final path = Path();
      if (phase == VerificationPhase.success) {
        path
          ..moveTo(p(-0.17, 0.01).dx, p(-0.17, 0.01).dy)
          ..lineTo(p(-0.05, 0.13).dx, p(-0.05, 0.13).dy)
          ..lineTo(p(0.18, -0.12).dx, p(0.18, -0.12).dy);
      } else {
        path
          ..moveTo(p(-0.13, -0.13).dx, p(-0.13, -0.13).dy)
          ..lineTo(p(0.13, 0.13).dx, p(0.13, 0.13).dy)
          ..moveTo(p(0.13, -0.13).dx, p(0.13, -0.13).dy)
          ..lineTo(p(-0.13, 0.13).dx, p(-0.13, 0.13).dy);
      }
      final metrics = path.computeMetrics().toList();
      final total = metrics.fold(0.0, (sum, m) => sum + m.length);
      var left = total * mark;
      for (final metric in metrics) {
        if (left <= 0) break;
        canvas.drawPath(
          metric.extractPath(0, math.min(left, metric.length)),
          line,
        );
        left -= metric.length;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VerificationPainter old) =>
      old.phase != phase ||
      old.base != base ||
      old.result != result ||
      old.track != track ||
      old.stroke != stroke;
}
