import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Viewfinder that searches, then snaps onto the code it found.
///
/// Put your camera preview in [child] and set [found] to the code's position
/// when your scanner reports one.
class ScanFrame extends StatefulWidget {
  /// Creates a scanner overlay.
  const ScanFrame({
    super.key,
    required this.child,
    this.found,
    this.inset = 44,
    this.cornerLength = 30,
    this.cornerRadius = 16,
    this.strokeWidth = 5,
    this.color = Colors.white,
    this.foundColor = const Color(0xFF3DDC97),
    this.shade = const Color(0x8C0B0E14),
    this.period = const Duration(milliseconds: 2200),
    this.lockDuration = const Duration(milliseconds: 620),
    this.onLocked,
    this.semanticLabel = 'Code scanner',
  });

  /// Camera preview or image.
  final Widget child;

  /// Where the code is, as fractions of the frame, or null while searching.
  final Rect? found;

  /// Distance of the resting frame from the edges.
  final double inset;

  /// Length of each corner bracket.
  final double cornerLength;

  /// Radius of each corner bracket.
  final double cornerRadius;

  /// Bracket thickness.
  final double strokeWidth;

  /// Bracket colour while searching.
  final Color color;

  /// Bracket colour once locked.
  final Color foundColor;

  /// Shade over everything outside the frame.
  final Color shade;

  /// Time for the scan line to go down and up.
  final Duration period;

  /// Time to lock on.
  final Duration lockDuration;

  /// Called when the brackets have closed on the code.
  final VoidCallback? onLocked;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<ScanFrame> with TickerProviderStateMixin {
  late final AnimationController _search = AnimationController(
    vsync: this,
    duration: widget.period,
  );
  late final AnimationController _lock =
      AnimationController(vsync: this, duration: widget.lockDuration)
        ..addStatusListener((s) {
          if (s.isCompleted) Motion.report(widget.onLocked);
        });
  Rect? _last;

  void _sync() {
    if (widget.found == null) {
      Motion.drive(context, _lock, 0);
      Motion.loop(context, _search, rest: 0.25);
    } else {
      _last = widget.found;
      _search.stop();
      Motion.drive(context, _lock, 1);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ScanFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _lock.duration = widget.lockDuration;
    if (oldWidget.period != widget.period) {
      _search
        ..stop()
        ..duration = widget.period;
    }
    _sync();
  }

  @override
  void dispose() {
    _search.dispose();
    _lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    value: widget.found == null ? 'Searching' : 'Code found',
    liveRegion: true,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        ExcludeSemantics(child: widget.child),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ScanPainter(_search, _lock, _last, widget),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ScanPainter extends CustomPainter {
  _ScanPainter(this.search, this.lock, this.target, this.config)
    : super(repaint: Listenable.merge([search, lock]));

  final Animation<double> search;
  final Animation<double> lock;
  final Rect? target;
  final ScanFrame config;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.max(
      20.0,
      math.min(size.width, size.height) - config.inset * 2,
    );
    // Breathes while it searches.
    final breath = 3 * math.sin(search.value * math.pi * 2) * (1 - lock.value);
    final rest = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    ).inflate(breath);
    final aim = target == null
        ? rest
        : Rect.fromLTRB(
            target!.left * size.width,
            target!.top * size.height,
            target!.right * size.width,
            target!.bottom * size.height,
          ).inflate(12);
    final snap = const SpringCurve(damping: 0.62).transform(lock.value);
    final frame = Rect.lerp(rest, aim, snap)!;
    final color = Color.lerp(
      config.color,
      config.foundColor,
      const Interval(0.1, 0.45).transform(lock.value),
    )!;
    final r = math.min(config.cornerRadius, frame.shortestSide / 2);
    final hole = RRect.fromRectAndRadius(frame, Radius.circular(r));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(hole),
      Paint()..color = config.shade,
    );

    final flash = math.sin(
      const Interval(0.25, 0.8).transform(lock.value) * math.pi,
    );
    if (flash > 0) {
      canvas.drawRRect(
        hole,
        Paint()..color = config.foundColor.withValues(alpha: 0.28 * flash),
      );
    }

    final line = 1.0 - math.min(1.0, lock.value * 4);
    if (line > 0) {
      final phase = search.value * 2;
      final down = phase < 1;
      final p = Curves.easeInOut.transform(down ? phase : 2 - phase);
      final y = frame.top + frame.height * (0.06 + 0.88 * p);
      const tail = 46.0;
      final trail = Rect.fromLTRB(
        frame.left + 8,
        down ? y - tail : y,
        frame.right - 8,
        down ? y : y + tail,
      );
      canvas
        ..save()
        ..clipRRect(hole)
        ..drawRect(
          trail,
          Paint()
            ..shader = LinearGradient(
              begin: down ? Alignment.topCenter : Alignment.bottomCenter,
              end: down ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [
                color.withValues(alpha: 0),
                color.withValues(alpha: 0.34 * line),
              ],
            ).createShader(trail),
        )
        ..drawLine(
          Offset(frame.left + 8, y),
          Offset(frame.right - 8, y),
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: line),
        )
        ..restore();
    }

    final bracket = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = config.strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    // Brackets grow until they meet, closing the frame.
    final half = frame.shortestSide / 2;
    final reach =
        math.min(config.cornerLength, half) +
        (half - math.min(config.cornerLength, half)) *
            const Interval(
              0.35,
              0.9,
              curve: Curves.easeInOut,
            ).transform(lock.value);
    for (final (corner, sx, sy) in [
      (frame.topLeft, 1.0, 1.0),
      (frame.topRight, -1.0, 1.0),
      (frame.bottomRight, -1.0, -1.0),
      (frame.bottomLeft, 1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(corner.dx, corner.dy + sy * math.max(reach, r))
          ..lineTo(corner.dx, corner.dy + sy * r)
          ..quadraticBezierTo(
            corner.dx,
            corner.dy,
            corner.dx + sx * r,
            corner.dy,
          )
          ..lineTo(corner.dx + sx * math.max(reach, r), corner.dy),
        bracket,
      );
    }
  }

  @override
  bool shouldRepaint(_ScanPainter old) =>
      old.target != target || old.config != config;
}
