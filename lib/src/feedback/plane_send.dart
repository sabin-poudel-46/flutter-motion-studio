import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A note that folds itself into a paper plane and flies off.
class PlaneSend extends StatefulWidget {
  /// Creates a note that can be sent.
  const PlaneSend({
    super.key,
    required this.sent,
    required this.child,
    this.after,
    this.size = const Size(230, 170),
    this.paperColor = const Color(0xFFFFFDF6),
    this.flight = const Offset(210, -230),
    this.duration = const Duration(milliseconds: 1700),
    this.onGone,
  });

  /// Whether the note has been sent. Set it when it really has.
  final bool sent;

  /// What is written on the note.
  final Widget child;

  /// Shown in place of the note once it has gone.
  final Widget? after;

  /// Size of the note.
  final Size size;

  /// Paper colour.
  final Color paperColor;

  /// Where the plane leaves to, from the middle of the note.
  final Offset flight;

  /// Folding and flying together.
  final Duration duration;

  /// Called when the plane is out of sight.
  final VoidCallback? onGone;

  @override
  State<PlaneSend> createState() => _PlaneSendState();
}

class _PlaneSendState extends State<PlaneSend> with TickerProviderStateMixin {
  late final AnimationController _go =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        value: widget.sent ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) Motion.report(widget.onGone);
      });
  // A new note is laid down, rather than the old one flying back.
  late final AnimationController _lay = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: 1,
  );

  @override
  void didUpdateWidget(PlaneSend oldWidget) {
    super.didUpdateWidget(oldWidget);
    _go.duration = widget.duration;
    if (oldWidget.sent == widget.sent) return;
    if (widget.sent) {
      Motion.drive(context, _go, 1);
    } else {
      _go.value = 0;
      Motion.play(context, _lay);
    }
  }

  @override
  void dispose() {
    _go.dispose();
    _lay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final after = widget.after;
    return SizedBox.fromSize(
      size: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_go, _lay]),
        builder: (context, _) {
          final t = _go.value;
          final lay = MotionCurves.enter.transform(_lay.value);
          final words = (1 - t / 0.12).clamp(0.0, 1.0);
          final news = ((t - 0.72) / 0.28).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              if (after != null && news > 0)
                Opacity(
                  opacity: news,
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      10 * (1 - MotionCurves.enter.transform(news)),
                    ),
                    child: Center(child: after),
                  ),
                ),
              if (t < 1)
                Opacity(
                  opacity: lay,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - lay)),
                    child: CustomPaint(
                      painter: _PlanePainter(
                        t,
                        widget.paperColor,
                        widget.flight,
                      ),
                      child: words > 0
                          ? Opacity(opacity: words, child: widget.child)
                          : null,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PlanePainter extends CustomPainter {
  _PlanePainter(this.t, this.paper, this.flight);
  final double t;
  final Color paper;
  final Offset flight;

  static double _part(double t, double a, double b, Curve c) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final corners = _part(t, 0.08, 0.28, Curves.easeInOutCubic);
    final half = _part(t, 0.26, 0.46, Curves.easeInOutCubic);
    final turn = _part(t, 0.4, 0.62, Curves.easeInOut);
    final fly = _part(t, 0.52, 1, Curves.easeInCubic);
    final w = size.width / 2;
    final h = size.height / 2;
    Offset at(double x, double y) => Offset(x * w, y * h);
    Offset mix(Offset a, Offset b, double k) => Offset.lerp(a, b, k)!;

    // Backs up a touch, then leaves along a rising curve.
    final back = math.sin(_part(t, 0.44, 0.62, Curves.easeInOut) * math.pi);
    final way = Offset(
      flight.dx * fly,
      flight.dy * fly - math.sin(fly * math.pi) * 26,
    );
    final heading = math.atan2(flight.dy, flight.dx) + math.pi / 2;
    if (fly > 0 && fly < 1) {
      final pen = Paint()
        ..color = paper.withValues(alpha: 0.85 * (1 - fly))
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final dir = Offset.fromDirection(math.atan2(flight.dy, flight.dx));
      final side = Offset(-dir.dy, dir.dx);
      for (final (s, long) in [(-15.0, 26.0), (0.0, 44.0), (15.0, 30.0)]) {
        final from = size.center(Offset.zero) + way - dir * 52 + side * s;
        canvas.drawLine(
          from,
          from - dir * (long * math.sin(fly * math.pi)),
          pen,
        );
      }
    }
    canvas
      ..save()
      ..translate(size.width / 2 + way.dx, size.height / 2 + way.dy + 10 * back)
      ..rotate(heading * turn)
      ..scale(1 - 0.42 * half - 0.28 * fly);

    // Each half of the sheet is one shape, from a rectangle to a wing.
    List<Offset> wing(double s) {
      final nose = mix(at(0, -1), const Offset(0, -74), half);
      final a = mix(
        mix(at(s, -1), at(s, -0.05), corners),
        Offset(s * 30, 26),
        half,
      );
      final b = mix(at(s, 1), Offset(s * 52, 62), half);
      final c = mix(at(0, 1), Offset(s * 9, 50), half);
      return [nose, a, b, c];
    }

    final all = Path();
    for (final s in [-1.0, 1.0]) {
      all.addPolygon(wing(s), true);
    }
    canvas.drawShadow(all, Colors.black, 3 + 5 * half, false);
    for (final s in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()..addPolygon(wing(s), true),
        Paint()
          ..color = Color.lerp(
            paper,
            Colors.black,
            (s > 0 ? 0.13 : 0.03) * half,
          )!,
      );
    }
    // The folded corners lie on top until the sheet is halved.
    if (corners > 0 && half < 1) {
      for (final s in [-1.0, 1.0]) {
        final tip = mix(at(s, -1), at(0.02 * s, -0.05), corners);
        canvas.drawPath(
          Path()..addPolygon([
            at(0, -1),
            mix(at(s, -1), at(s, -0.05), corners),
            tip,
          ], true),
          Paint()
            ..color = Color.lerp(
              paper,
              Colors.black,
              0.1,
            )!.withValues(alpha: 1 - half),
        );
      }
    }
    // Keel between the wings.
    if (half > 0) {
      canvas.drawPath(
        Path()..addPolygon([
          mix(at(0, -1), const Offset(0, -74), half),
          mix(at(0, 1), const Offset(-9, 50), half),
          mix(at(0, 1), const Offset(0, 66), half),
          mix(at(0, 1), const Offset(9, 50), half),
        ], true),
        Paint()..color = Color.lerp(paper, Colors.black, 0.24 * half)!,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanePainter old) =>
      old.t != t || old.paper != paper || old.flight != flight;
}
