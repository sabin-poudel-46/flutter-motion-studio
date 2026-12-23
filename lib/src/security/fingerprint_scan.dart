import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// State of a [FingerprintScan].
enum ScanPhase {
  /// Waiting for a finger.
  idle,

  /// Reading. Loops until the phase changes.
  scanning,

  /// Your check accepted it.
  accepted,

  /// Your check rejected it.
  rejected,
}

/// Fingerprint whose ridges fill while reading and resolve into a result.
///
/// Visual feedback only. It performs no authentication: set [phase] from the
/// outcome of a real check, and never move it to accepted on a timer.
class FingerprintScan extends StatefulWidget {
  /// Creates a fingerprint.
  const FingerprintScan({
    super.key,
    required this.phase,
    this.size = 170,
    this.strokeWidth = 6,
    this.color,
    this.trackColor,
    this.acceptedColor = const Color(0xFF16875A),
    this.rejectedColor = const Color(0xFFCB3440),
    this.period = const Duration(milliseconds: 1700),
    this.resolveDuration = const Duration(milliseconds: 850),
    this.onResolved,
    this.labels = const {
      ScanPhase.idle: 'Touch the sensor',
      ScanPhase.scanning: 'Reading fingerprint',
      ScanPhase.accepted: 'Fingerprint accepted',
      ScanPhase.rejected: 'Not recognised',
    },
  });

  /// Current state.
  final ScanPhase phase;

  /// Width. The print is a little taller.
  final double size;

  /// Ridge thickness.
  final double strokeWidth;

  /// Colour of the ridges as they are read. Defaults to primary.
  final Color? color;

  /// Colour of ridges not read yet.
  final Color? trackColor;

  /// Colour when accepted.
  final Color acceptedColor;

  /// Colour when rejected.
  final Color rejectedColor;

  /// Time for one pass over the print.
  final Duration period;

  /// Length of the ending.
  final Duration resolveDuration;

  /// Called when the ending has played.
  final VoidCallback? onResolved;

  /// Announced to screen readers for each phase.
  final Map<ScanPhase, String> labels;

  @override
  State<FingerprintScan> createState() => _FingerprintScanState();
}

class _FingerprintScanState extends State<FingerprintScan>
    with TickerProviderStateMixin {
  late final AnimationController _read = AnimationController(
    vsync: this,
    duration: widget.period,
  );
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _end =
      AnimationController(vsync: this, duration: widget.resolveDuration)
        ..addStatusListener((s) {
          if (s.isCompleted) Motion.report(widget.onResolved);
        });
  late ScanPhase _result = widget.phase;

  bool get _done =>
      widget.phase == ScanPhase.accepted || widget.phase == ScanPhase.rejected;

  void _sync() {
    Motion.drive(context, _fill, widget.phase == ScanPhase.idle ? 0 : 1);
    if (widget.phase == ScanPhase.scanning) {
      _end.value = 0;
      Motion.loop(context, _read, rest: 0.5);
    } else {
      _read.stop();
      if (_done) {
        _result = widget.phase;
        Motion.play(context, _end);
      } else {
        _end.value = 0;
      }
    }
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _sync();
  }

  @override
  void didUpdateWidget(FingerprintScan oldWidget) {
    super.didUpdateWidget(oldWidget);
    _read.duration = widget.period;
    _end.duration = widget.resolveDuration;
    if (oldWidget.phase != widget.phase) _sync();
  }

  @override
  void dispose() {
    _read.dispose();
    _fill.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.labels[widget.phase],
      liveRegion: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.size, widget.size * 1.16),
          painter: _PrintPainter(
            read: _read,
            fill: _fill,
            end: _end,
            accepted: _result != ScanPhase.rejected,
            stroke: widget.strokeWidth,
            color: widget.color ?? scheme.primary,
            track:
                widget.trackColor ?? scheme.onSurface.withValues(alpha: 0.17),
            result: _result == ScanPhase.rejected
                ? widget.rejectedColor
                : widget.acceptedColor,
          ),
        ),
      ),
    );
  }
}

class _PrintPainter extends CustomPainter {
  _PrintPainter({
    required this.read,
    required this.fill,
    required this.end,
    required this.accepted,
    required this.stroke,
    required this.color,
    required this.track,
    required this.result,
  }) : super(repaint: Listenable.merge([read, fill, end]));

  final Animation<double> read;
  final Animation<double> fill;
  final Animation<double> end;
  final bool accepted;
  final double stroke;
  final Color color;
  final Color track;
  final Color result;

  /// Ridges as arches of growing width around one core, with natural breaks.
  static List<Path> _ridges(Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final top = h * 0.46;
    final paths = <Path>[];
    // Per arch: radius, left leg, right leg, both as shares of the height.
    for (final (r, left, right) in const [
      (0.09, 0.74, 0.92),
      (0.20, 0.9, 0.84),
      (0.31, 0.83, 0.93),
      (0.42, 0.72, 0.78),
    ]) {
      final x = w * r;
      paths.add(
        Path()
          ..moveTo(cx - x * (1 - (left - 0.7) * 0.5), h * left)
          ..quadraticBezierTo(cx - x, h * (left + 0.46) / 2, cx - x, top)
          ..arcToPoint(Offset(cx + x, top), radius: Radius.circular(x))
          ..quadraticBezierTo(
            cx + x,
            h * (right + 0.46) / 2,
            cx + x * (1 - (right - 0.7) * 0.4),
            h * right,
          ),
      );
    }
    // Short outer ridge over the crown.
    final crown = Rect.fromCircle(
      center: Offset(cx, top),
      radius: w * 0.42 + w * 0.0,
    );
    paths.add(
      Path()..addArc(
        Rect.fromLTRB(
          crown.left - w * 0.03,
          h * 0.02,
          crown.right + w * 0.03,
          h * 0.86,
        ),
        -math.pi * 0.8,
        math.pi * 0.6,
      ),
    );
    return paths;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final e = end.value;
    final c = size.center(Offset.zero);
    Paint pen(Color color, [double? width]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width ?? stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    // A rejection shakes; the print then stays, ready for another try.
    if (e > 0 && !accepted) {
      canvas.translate(math.sin(e * math.pi * 7) * 9 * (1 - e), 0);
    }
    // Acceptance draws the ridges into the centre to make room for the tick.
    final retract = accepted
        ? const Interval(0, 0.5, curve: Curves.easeInOutCubic).transform(e)
        : 0.0;
    final paths = _ridges(size);
    for (final (i, path) in paths.indexed) {
      final m = path.computeMetrics().first;
      final late = i / paths.length * 0.35;
      final gone = ((retract - late) / (1 - 0.35)).clamp(0.0, 1.0);
      if (gone >= 1) continue;
      final from = m.length / 2 * gone;
      final to = m.length - from;
      final whole = m.extractPath(from, to);
      canvas.drawPath(
        whole,
        pen(track.withValues(alpha: track.a * (1 - gone))),
      );
      if (fill.value <= 0) continue;
      final Color ink;
      if (e > 0) {
        ink = Color.lerp(color, result, math.min(1, e * 4))!;
      } else {
        ink = color;
      }
      // Ridges fill from the crown outwards, one after another.
      final own = ((fill.value - late) / 0.65).clamp(0.0, 1.0);
      final half = m.length / 2 * Curves.easeOut.transform(own);
      if (half <= 0) continue;
      canvas.drawPath(
        m.extractPath(
          math.max(from, m.length / 2 - half),
          math.min(to, m.length / 2 + half),
        ),
        pen(ink.withValues(alpha: 1 - gone * 0.6)),
      );
    }

    if (read.isAnimating) {
      // A bright band passes over the ridges only.
      final p = read.value * 2;
      final y = size.height * Curves.easeInOutSine.transform(p < 1 ? p : 2 - p);
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            -stroke,
            y - size.height * 0.09,
            size.width + stroke,
            y + size.height * 0.09,
          ),
        );
      for (final path in paths) {
        canvas.drawPath(
          path,
          pen(Color.lerp(color, Colors.white, 0.62)!, stroke + 0.5),
        );
      }
      canvas.restore();
    }

    if (!accepted || e <= 0) return;
    final ring = const Interval(
      0.32,
      0.72,
      curve: Curves.easeInOutCubic,
    ).transform(e);
    final tick = const Interval(0.6, 1, curve: Curves.easeOut).transform(e);
    final r = size.width * 0.4;
    if (ring > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        math.pi * 2 * ring,
        false,
        pen(result),
      );
    }
    if (tick > 0) {
      final mark = Path()
        ..moveTo(c.dx - r * 0.42, c.dy + r * 0.04)
        ..lineTo(c.dx - r * 0.1, c.dy + r * 0.35)
        ..lineTo(c.dx + r * 0.46, c.dy - r * 0.32);
      final m = mark.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * tick),
        pen(result, stroke * 1.25),
      );
    }
  }

  @override
  bool shouldRepaint(_PrintPainter old) => true;
}
