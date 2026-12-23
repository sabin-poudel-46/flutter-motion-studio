import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A sweeping pulse line at a given rate.
///
/// This is an illustration, not a medical trace: the shape of the beat is
/// drawn, and only [rate] is real.
class PulseTrace extends StatefulWidget {
  /// Creates a pulse line.
  const PulseTrace({
    super.key,
    required this.rate,
    this.running = true,
    this.height = 110,
    this.color = const Color(0xFFE5484D),
    this.strokeWidth = 3,
    this.window = const Duration(milliseconds: 2600),
    this.gap = 0.12,
    this.onBeat,
    this.semanticLabel = 'Heart rate',
  }) : assert(rate > 0, 'rate must be above zero');

  /// Beats per minute.
  final double rate;

  /// Whether the line moves. When false it finishes on a flat, dim line.
  final bool running;

  /// Height of the trace.
  final double height;

  /// Line colour.
  final Color color;

  /// Line thickness.
  final double strokeWidth;

  /// Time for the pen to cross the width.
  final Duration window;

  /// Share of the width wiped clean ahead of the pen.
  final double gap;

  /// Called on each beat, for a haptic tap or a pulsing icon.
  final VoidCallback? onBeat;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<PulseTrace> createState() => _PulseTraceState();
}

class _PulseTraceState extends State<PulseTrace>
    with SingleTickerProviderStateMixin {
  static const _n = 660;

  late final Ticker _ticker;
  final ValueNotifier<double> _pen = ValueNotifier(0);
  final List<double> _trace = List.filled(_n, 0);
  double _beat = 0.6;
  double _strength = 0;
  int _written = 0;
  Duration _last = Duration.zero;
  bool _started = false;

  /// One beat: small rise, sharp spike, dip, soft wave.
  static double _shape(double t) {
    double bump(double at, double width, double height) {
      final d = (t - at) / width;
      return height * math.exp(-d * d);
    }

    return bump(0.2, 0.035, 0.13) -
        bump(0.285, 0.011, 0.16) +
        bump(0.315, 0.015, 1) -
        bump(0.35, 0.014, 0.34) +
        bump(0.52, 0.055, 0.24);
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      // Starts with a full line, so the first sweep has something to replace.
      if (widget.running) {
        final beats = widget.window.inMicroseconds / 6e7 * widget.rate;
        for (var i = 0; i < _n; i++) {
          _trace[i] = _shape((i / _n * beats) % 1);
        }
        _strength = 1;
      }
    }
    _sync();
  }

  @override
  void didUpdateWidget(PulseTrace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (Motion.reduced(context)) {
      _ticker.stop();
    } else if ((widget.running || _strength > 0) && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    final from = _pen.value;
    final advance = dt / (widget.window.inMicroseconds / 1e6);
    final to = from + advance;
    final beats = widget.rate / 60;
    final first = (from * _n).ceil();
    final last = (to * _n).floor();
    // Every column gets the value from the moment the pen passed it.
    for (var i = first; i <= last; i++) {
      final ago = (to - i / _n) / math.max(1e-9, advance) * dt;
      _trace[i % _n] = _shape((_beat + (dt - ago) * beats) % 1) * _strength;
      if (!widget.running) _written++;
    }
    final next = _beat + dt * beats;
    if (_beat < 0.315 && next >= 0.315 && widget.running) {
      widget.onBeat?.call();
    }
    _beat = next % 1;
    _strength +=
        ((widget.running ? 1 : 0) - _strength) * (1 - math.exp(-dt * 9));
    if (widget.running) {
      _written = 0;
    } else if (_written > _n && _strength < 0.01) {
      // One whole sweep of silence, then sleep.
      _strength = 0;
      _trace.fillRange(0, _n, 0);
      _ticker.stop();
    }
    _pen.value = to % 1;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    value: widget.running
        ? '${widget.rate.round()} beats per minute'
        : 'Paused',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.fromHeight(widget.height),
        painter: _TracePainter(
          _pen,
          _trace,
          widget.color,
          widget.strokeWidth,
          widget.gap,
          live: !Motion.reduced(context),
        ),
      ),
    ),
  );
}

class _TracePainter extends CustomPainter {
  _TracePainter(
    this.pen,
    this.trace,
    this.color,
    this.stroke,
    this.gap, {
    required this.live,
  }) : super(repaint: pen);

  final ValueNotifier<double> pen;
  final List<double> trace;
  final Color color;
  final double stroke;
  final double gap;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final n = trace.length;
    final edge = stroke * 2.4;
    final low = size.height * 0.72;
    final tall = low - edge;
    Offset at(int i) => Offset(
      edge + (size.width - edge * 2) * i / (n - 1),
      low - trace[i] * tall,
    );
    final head = live ? pen.value * n : n - 1.0;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Drawn in slices, each a little fainter the older it is.
    const slices = 14;
    final visible = live ? n * (1 - gap) : n.toDouble();
    for (var s = 0; s < slices; s++) {
      final a = (visible * s / slices).floor();
      final b = (visible * (s + 1) / slices).floor();
      final path = Path();
      var down = false;
      for (var k = a; k <= b; k++) {
        final i = (head - visible + k).floor();
        final j = (i % n + n) % n;
        // Lift the pen where the line wraps round.
        if (!down || j == 0) {
          path.moveTo(at(j).dx, at(j).dy);
          down = true;
        } else {
          path.lineTo(at(j).dx, at(j).dy);
        }
      }
      canvas.drawPath(
        path,
        line
          ..color = color.withValues(
            alpha: live ? 0.12 + 0.88 * math.pow((s + 1) / slices, 1.5) : 1,
          ),
      );
    }
    if (live) {
      final p = at(head.floor().clamp(0, n - 1));
      canvas
        ..drawCircle(
          p,
          stroke * 2.2,
          Paint()..color = color.withValues(alpha: 0.25),
        )
        ..drawCircle(p, stroke * 1.25, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.color != color || old.stroke != stroke || old.live != live;
}
