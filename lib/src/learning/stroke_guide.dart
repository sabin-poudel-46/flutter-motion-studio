import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Teaches a letter: shows each stroke, then lets the learner trace it.
///
/// Ink only flows while the finger follows the stroke in the right direction.
class StrokeGuide extends StatefulWidget {
  /// Creates a tracing exercise.
  const StrokeGuide({
    super.key,
    required this.strokes,
    this.size = 260,
    this.strokeWidth = 0.13,
    this.tolerance = 0.15,
    this.color,
    this.guideColor,
    this.demonstrate = true,
    this.demoDuration = const Duration(milliseconds: 1100),
    this.onStroke,
    this.onCompleted,
    this.semanticLabel = 'Trace the letter',
  });

  /// Strokes in writing order, drawn inside a unit square.
  final List<Path> strokes;

  /// Side of the writing area.
  final double size;

  /// Ink width as a share of [size].
  final double strokeWidth;

  /// How far the finger may stray, as a share of [size].
  final double tolerance;

  /// Ink colour. Defaults to primary.
  final Color? color;

  /// Colour of the letter still to be written.
  final Color? guideColor;

  /// Whether a pen shows each stroke first. Off under reduced motion.
  final bool demonstrate;

  /// Time to show one stroke.
  final Duration demoDuration;

  /// Called with the index of each finished stroke.
  final ValueChanged<int>? onStroke;

  /// Called when the whole letter is written.
  final VoidCallback? onCompleted;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<StrokeGuide> createState() => _StrokeGuideState();
}

class _StrokeGuideState extends State<StrokeGuide>
    with TickerProviderStateMixin {
  late final AnimationController _demo = AnimationController(
    vsync: this,
    duration: widget.demoDuration,
  );
  late final AnimationController _done = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  int _stroke = 0;
  double _ink = 0;
  bool _writing = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _show();
  }

  @override
  void didUpdateWidget(StrokeGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    _demo.duration = widget.demoDuration;
  }

  void _show() {
    if (widget.demonstrate && !Motion.reduced(context)) {
      _demo.forward(from: 0);
    }
  }

  void _trace(Offset local) {
    if (_stroke >= widget.strokes.length) return;
    final p = local / widget.size;
    final metric = widget.strokes[_stroke].computeMetrics().first;
    // Look only a short way ahead: skipping to the end is not writing.
    var best = double.infinity;
    var at = _ink;
    final end = math.min(metric.length, _ink + 0.2);
    for (var d = _ink; d <= end; d += 0.008) {
      final gap = (metric.getTangentForOffset(d)!.position - p).distance;
      if (gap < best) {
        best = gap;
        at = d;
      }
    }
    if (best > widget.tolerance) return;
    if (!_writing) {
      _writing = true;
      _demo.stop();
    }
    setState(() => _ink = at);
    if (at >= metric.length - 0.035) _finish();
  }

  void _finish() {
    final finished = _stroke;
    setState(() {
      _stroke++;
      _ink = 0;
      _writing = false;
    });
    widget.onStroke?.call(finished);
    if (_stroke == widget.strokes.length) {
      _demo.value = 0;
      Motion.play(context, _done);
      widget.onCompleted?.call();
    } else {
      _show();
    }
  }

  void _lift() {
    if (_writing) setState(() => _writing = false);
  }

  @override
  void dispose() {
    _demo.dispose();
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final complete = _stroke >= widget.strokes.length;
    return Semantics(
      label: widget.semanticLabel,
      value: complete
          ? 'Finished'
          : 'Stroke ${_stroke + 1} of ${widget.strokes.length}',
      hint: complete ? null : 'Double tap to complete this stroke',
      onTap: complete ? null : _finish,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onPanDown: (d) => _trace(d.localPosition),
        onPanUpdate: (d) => _trace(d.localPosition),
        onPanEnd: (_) => _lift(),
        onPanCancel: _lift,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _StrokePainter(
              demo: _demo,
              done: _done,
              strokes: widget.strokes,
              current: _stroke,
              ink: _ink,
              writing: _writing,
              width: widget.strokeWidth,
              color: widget.color ?? scheme.primary,
              guide:
                  widget.guideColor ?? scheme.onSurface.withValues(alpha: 0.12),
              paper: scheme.surface,
            ),
          ),
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  _StrokePainter({
    required this.demo,
    required this.done,
    required this.strokes,
    required this.current,
    required this.ink,
    required this.writing,
    required this.width,
    required this.color,
    required this.guide,
    required this.paper,
  }) : super(repaint: Listenable.merge([demo, done]));

  final Animation<double> demo;
  final Animation<double> done;
  final List<Path> strokes;
  final int current;
  final double ink;
  final bool writing;
  final double width;
  final Color color;
  final Color guide;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width, size.height);
    Paint pen(Color c, [double? w]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w ?? width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    // One path for the guide, so crossings do not turn darker.
    final rest = Path();
    for (final s in strokes) {
      rest.addPath(s, Offset.zero);
    }
    canvas.drawPath(rest, pen(guide));

    // The finished letter takes a breath, stroke by stroke.
    for (var i = 0; i < math.min(current, strokes.length); i++) {
      final t = (done.value * 1.6 - 0.3 * i).clamp(0.0, 1.0);
      final swell = math.sin(t * math.pi) * 0.28;
      canvas.drawPath(strokes[i], pen(color, width * (1 + swell)));
    }
    if (current >= strokes.length) return;

    final metric = strokes[current].computeMetrics().first;
    if (ink > 0) canvas.drawPath(metric.extractPath(0, ink), pen(color));

    if (demo.isAnimating) {
      final t = Curves.easeInOutSine.transform(demo.value);
      final fade =
          1 -
          const Interval(0.82, 1, curve: Curves.easeIn).transform(demo.value);
      final to = ink + (metric.length - ink) * t;
      final from = math.max(ink, to - 0.55);
      canvas.drawPath(
        metric.extractPath(from, to),
        pen(color.withValues(alpha: 0.35 * fade)),
      );
      final p = metric.getTangentForOffset(to)!.position;
      canvas.drawCircle(
        p,
        width * 0.34,
        Paint()..color = color.withValues(alpha: fade),
      );
    }

    // Where to put the finger, and which way to go.
    final here = metric.getTangentForOffset(ink)!;
    canvas.drawCircle(
      here.position,
      width * (writing ? 0.62 : 0.42),
      Paint()..color = writing ? color : paper,
    );
    if (!writing) {
      final way = metric.getTangentForOffset(
        math.min(metric.length, ink + 0.05),
      )!;
      final a = (way.position - here.position).direction;
      final u = Offset.fromDirection(a, width * 0.17);
      final v = Offset.fromDirection(a + math.pi / 2, width * 0.17);
      final p = here.position;
      canvas.drawPath(
        Path()
          ..moveTo((p - u * 0.5 - v).dx, (p - u * 0.5 - v).dy)
          ..lineTo((p + u * 0.7).dx, (p + u * 0.7).dy)
          ..lineTo((p - u * 0.5 + v).dx, (p - u * 0.5 + v).dy),
        pen(color, width * 0.13),
      );
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}
