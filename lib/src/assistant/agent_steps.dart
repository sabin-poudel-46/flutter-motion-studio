import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Progress of one step.
enum StepStatus {
  /// Not started.
  waiting,

  /// Under way.
  running,

  /// Finished.
  done,

  /// Went wrong.
  failed,
}

/// One step of an [AgentSteps] list.
class AgentStep {
  /// Creates a step.
  const AgentStep(this.title, this.status, {this.detail});

  /// What is being done.
  final String title;

  /// How far it is.
  final StepStatus status;

  /// Shown under the title while running or after a failure.
  final String? detail;
}

/// A plan that works itself off, one step handing over to the next.
class AgentSteps extends StatefulWidget {
  /// Creates a list of steps.
  const AgentSteps({
    super.key,
    required this.steps,
    this.color,
    this.failedColor = const Color(0xFFFF6B6B),
    this.markSize = 26,
    this.spacing = 20,
    this.duration = const Duration(milliseconds: 420),
  });

  /// Steps in order. Waiting steps after the first are shown dimmed.
  final List<AgentStep> steps;

  /// Colour of progress. Defaults to primary.
  final Color? color;

  /// Colour of a failure.
  final Color failedColor;

  /// Diameter of the marks.
  final double markSize;

  /// Space between steps.
  final double spacing;

  /// Time for a step to change state.
  final Duration duration;

  @override
  State<AgentSteps> createState() => _AgentStepsState();
}

class _AgentStepsState extends State<AgentSteps>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  void _sync() {
    if (widget.steps.any((s) => s.status == StepStatus.running)) {
      Motion.loop(context, _spin, rest: 0.2);
    } else {
      _spin.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AgentSteps oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, step) in widget.steps.indexed)
        _row(context, step, last: i == widget.steps.length - 1),
    ],
  );

  Widget _row(BuildContext context, AgentStep step, {required bool last}) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, widget.duration);
    final s = step.status;
    final open =
        step.detail != null &&
        (s == StepStatus.running || s == StepStatus.failed);
    return Semantics(
      label: step.title,
      value: open ? '${s.name}, ${step.detail}' : s.name,
      liveRegion: s == StepStatus.running || s == StepStatus.failed,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: s == StepStatus.done ? 1 : 0),
        duration: time * 1.4,
        builder: (context, done, child) => CustomPaint(
          painter: last
              ? null
              : _LinePainter(
                  const Interval(
                    0.35,
                    1,
                    curve: Curves.easeInOut,
                  ).transform(done),
                  widget.markSize,
                  widget.color ?? scheme.primary,
                  scheme.onSurface.withValues(alpha: 0.18),
                ),
          child: child,
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : widget.spacing),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: s.index >= StepStatus.done.index ? 1 : 0),
                duration: time,
                builder: (context, end, _) => TweenAnimationBuilder<double>(
                  tween: Tween(end: s == StepStatus.waiting ? 0 : 1),
                  duration: time,
                  builder: (context, begun, _) => CustomPaint(
                    size: Size.square(widget.markSize),
                    painter: _MarkPainter(
                      _spin,
                      begun: begun,
                      end: end,
                      failed: s == StepStatus.failed,
                      color: s == StepStatus.failed
                          ? widget.failedColor
                          : widget.color ?? scheme.primary,
                      track: scheme.onSurface.withValues(alpha: 0.26),
                      glyph: s == StepStatus.failed
                          ? Colors.white
                          : scheme.onPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: AnimatedOpacity(
                  duration: time,
                  opacity: s == StepStatus.waiting ? 0.5 : 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(minHeight: widget.markSize),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          child: Text(
                            step.title,
                            style: TextStyle(
                              fontSize: 16.5,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: open ? 1 : 0),
                        duration: time,
                        curve: MotionCurves.move,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            step.detail ?? '',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.35,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        builder: (context, t, child) => t <= 0
                            ? const SizedBox(width: double.infinity)
                            : ClipRect(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  heightFactor: t,
                                  child: Opacity(opacity: t, child: child),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.t, this.mark, this.color, this.track);
  final double t;
  final double mark;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final x = mark / 2;
    final from = mark + 4;
    final to = size.height - 4;
    if (to <= from) return;
    final line = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x, from), Offset(x, to), line..color = track);
    if (t > 0) {
      canvas.drawLine(
        Offset(x, from),
        Offset(x, from + (to - from) * t),
        line..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.t != t || old.color != color || old.track != track;
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(
    this.spin, {
    required this.begun,
    required this.end,
    required this.failed,
    required this.color,
    required this.track,
    required this.glyph,
  }) : super(repaint: spin);

  final Animation<double> spin;
  final double begun;
  final double end;
  final bool failed;
  final Color color;
  final Color track;
  final Color glyph;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(c, r, pen..color = track);
    if (begun > 0 && end < 1) {
      // The arc closes into a full ring as the step ends.
      final base = 0.9 + 0.7 * math.sin(spin.value * math.pi * 2);
      final sweep = (base + 0.5) * begun;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        spin.value * math.pi * 4 - math.pi / 2,
        sweep + (math.pi * 2 - sweep) * Curves.easeIn.transform(end),
        false,
        pen..color = color,
      );
    }
    if (end <= 0) return;
    final pop = const SpringCurve(damping: 0.5).transform(end);
    canvas.drawCircle(c, (r + 1.3) * pop, Paint()..color = color);
    final draw = const Interval(0.35, 1, curve: Curves.easeOut).transform(end);
    final u = r * 0.92;
    final mark = failed
        ? (Path()
            ..moveTo(c.dx, c.dy - u * 0.5)
            ..lineTo(c.dx, c.dy + u * 0.12)
            ..moveTo(c.dx, c.dy + u * 0.52)
            ..lineTo(c.dx, c.dy + u * 0.53))
        : (Path()
            ..moveTo(c.dx - u * 0.45, c.dy + u * 0.03)
            ..lineTo(c.dx - u * 0.1, c.dy + u * 0.38)
            ..lineTo(c.dx + u * 0.5, c.dy - u * 0.34));
    for (final m in mark.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * draw), pen..color = glyph);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => true;
}
