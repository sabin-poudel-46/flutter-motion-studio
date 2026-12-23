import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Full-surface confirmation that floods outward from a check mark.
///
/// Wrap a screen or card with it and flip [completed] when the work is done.
class SuccessTakeover extends StatefulWidget {
  /// Creates a success takeover over [child].
  const SuccessTakeover({
    super.key,
    required this.completed,
    required this.child,
    required this.title,
    this.message,
    this.action,
    this.origin = Alignment.bottomCenter,
    this.color = const Color(0xFF12734A),
    this.foregroundColor = Colors.white,
    this.duration = const Duration(milliseconds: 1700),
    this.onCompleted,
  });

  /// Whether to show the confirmation.
  final bool completed;

  /// Content underneath.
  final Widget child;

  /// Headline.
  final String title;

  /// Supporting text.
  final String? message;

  /// Button or link shown last.
  final Widget? action;

  /// Where the flood starts, usually the position of the submit button.
  final Alignment origin;

  /// Flood colour.
  final Color color;

  /// Text and ring colour.
  final Color foregroundColor;

  /// Length of the sequence.
  final Duration duration;

  /// Called when everything has settled.
  final VoidCallback? onCompleted;

  @override
  State<SuccessTakeover> createState() => _SuccessTakeoverState();
}

class _SuccessTakeoverState extends State<SuccessTakeover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.3,
        value: widget.completed ? 1 : 0,
      )..addStatusListener((status) {
        if (status.isCompleted) Motion.report(widget.onCompleted);
      });

  @override
  void didUpdateWidget(SuccessTakeover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completed == widget.completed) return;
    if (Motion.reduced(context)) {
      _controller.value = widget.completed ? 1 : 0;
    } else {
      widget.completed ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_controller.value);

  Widget _rise(double begin, Widget child) {
    final t = _at(begin, begin + 0.28, MotionCurves.enter);
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 22 * (1 - t)), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.foregroundColor;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ExcludeSemantics(excluding: widget.completed, child: widget.child),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !widget.completed,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                if (_controller.isDismissed) return const SizedBox();
                return ClipPath(
                  clipper: _FloodClipper(
                    widget.origin,
                    _at(0, 0.36, MotionCurves.move),
                  ),
                  child: ColoredBox(
                    color: widget.color,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomPaint(
                              size: const Size.square(104),
                              painter: _StampPainter(
                                ring: _at(0.24, 0.5, MotionCurves.move),
                                check: _at(0.42, 0.62, Curves.easeOutCubic),
                                echo: _at(0.5, 0.9, Curves.easeOut),
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 24),
                            _rise(
                              0.52,
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  widget.title,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 25,
                                    letterSpacing: -0.5,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ),
                            if (widget.message != null) ...[
                              const SizedBox(height: 6),
                              _rise(
                                0.6,
                                Text(
                                  widget.message!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.4,
                                    color: ink.withValues(alpha: 0.82),
                                  ),
                                ),
                              ),
                            ],
                            if (widget.action != null) ...[
                              const SizedBox(height: 22),
                              _rise(0.7, widget.action!),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _FloodClipper extends CustomClipper<Path> {
  _FloodClipper(this.origin, this.t);

  final Alignment origin;
  final double t;

  @override
  Path getClip(Size size) {
    final center = origin.alongSize(size);
    final reach = Offset(
      math.max(center.dx, size.width - center.dx),
      math.max(center.dy, size.height - center.dy),
    ).distance;
    return Path()..addOval(Rect.fromCircle(center: center, radius: reach * t));
  }

  @override
  bool shouldReclip(_FloodClipper old) => old.t != t || old.origin != origin;
}

class _StampPainter extends CustomPainter {
  _StampPainter({
    required this.ring,
    required this.check,
    required this.echo,
    required this.color,
  });

  final double ring;
  final double check;
  final double echo;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.42;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.06
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    if (echo > 0 && echo < 1) {
      for (final lag in const [0.0, 0.25]) {
        final e = ((echo - lag) / (1 - lag)).clamp(0.0, 1.0);
        if (e == 0) continue;
        canvas.drawCircle(
          c,
          r * (1 + 0.75 * e),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * (1 - e) + 0.5
            ..color = color.withValues(alpha: 0.5 * (1 - e)),
        );
      }
    }
    if (ring > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        -math.pi * 2 * ring,
        false,
        paint,
      );
    }
    if (check > 0) {
      final path = Path()
        ..moveTo(c.dx - r * 0.42, c.dy + r * 0.04)
        ..lineTo(c.dx - r * 0.1, c.dy + r * 0.36)
        ..lineTo(c.dx + r * 0.46, c.dy - r * 0.32);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * check),
        paint..strokeWidth = size.shortestSide * 0.075,
      );
    }
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.ring != ring ||
      old.check != check ||
      old.echo != echo ||
      old.color != color;
}
