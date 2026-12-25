import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// An animator's drawing of a curve: every frame of a move on one sheet, with
/// the timing chart underneath. Drag it to scrub.
class SpacingChart extends StatefulWidget {
  const SpacingChart({
    super.key,
    required this.curve,
    this.color = pencil,
    this.arc = false,
    this.duration = const Duration(milliseconds: 1100),
    this.autoplay = true,
  });

  final Curve curve;
  final Color color;

  /// Whether the drawing travels along an arc. Used on the home screen.
  final bool arc;
  final Duration duration;
  final bool autoplay;

  @override
  State<SpacingChart> createState() => _SpacingChartState();
}

class _SpacingChartState extends State<SpacingChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 0.36,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.autoplay && !Motion.reduced(context)) {
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (mounted) _time.forward(from: 0);
      });
    }
  }

  @override
  void didUpdateWidget(SpacingChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.curve != widget.curve) Motion.play(context, _time);
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _scrub(double dx, double width) {
    _time.value = ((dx - _Sheet.inset) / (width - _Sheet.inset * 2)).clamp(
      0,
      1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => Semantics(
        slider: true,
        label: 'Timing chart. Drag to scrub, double tap to play',
        value: '${(_time.value * 100).round()}%',
        onTap: () => Motion.play(context, _time),
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            dragStartBehavior: DragStartBehavior.down,
            onTap: () => Motion.play(context, _time),
            onHorizontalDragStart: (d) =>
                _scrub(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _scrub(d.localPosition.dx, box.maxWidth),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _Sheet(
                  time: _time,
                  curve: widget.curve,
                  color: widget.color,
                  line: scheme.onSurface,
                  arc: widget.arc,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends CustomPainter {
  _Sheet({
    required this.time,
    required this.curve,
    required this.color,
    required this.line,
    required this.arc,
  }) : super(repaint: time);

  final Animation<double> time;
  final Curve curve;
  final Color color;
  final Color line;
  final bool arc;

  static const inset = 22.0;
  static const frames = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final chartY = size.height - 20;
    final radius = arc
        ? math.min(size.height * 0.13, size.width * 0.055)
        : math.min(size.height * 0.15, 17.0);
    final left = inset + radius;
    final span = size.width - inset * 2 - radius * 2;
    final floor = arc ? chartY - radius - 26 : (chartY - 14) / 2;
    final rise = arc ? floor - radius - 6 : 0.0;

    Offset at(double p) => Offset(
      left + span * p,
      floor - rise * 4 * p.clamp(0.0, 1.0) * (1 - p.clamp(0.0, 1.0)),
    );
    double eased(double t) => curve.transform(t.clamp(0.0, 1.0));

    // Construction lines in non-photo blue, as on a layout sheet.
    final guide = Paint()
      ..color = draft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    if (arc) {
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i <= 48; i++) {
        final o = at(i / 48);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, guide);
    } else {
      canvas.drawLine(at(0), at(1), guide);
    }

    void figure(double t, Paint paint) {
      final p = eased(t);
      const step = 0.02;
      final before = at(eased(t - step));
      final after = at(eased(t + step));
      final move = after - before;
      // Stretch with speed and keep the area, the first thing any animator
      // learns to do to a ball.
      final speed = (move.distance / (span * 0.16)).clamp(0.0, 1.0);
      final stretch = 1 + speed * (arc ? 0.75 : 0.5);
      canvas
        ..save()
        ..translate(at(p).dx, at(p).dy)
        ..rotate(move.distance < 0.01 ? 0 : move.direction)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 2 * stretch,
            height: radius * 2 / stretch,
          ),
          paint,
        )
        ..restore();
    }

    final now = time.value;
    for (var i = 0; i <= frames; i++) {
      final t = i / frames;
      final near = 1 - ((t - now).abs() * 3.2).clamp(0.0, 1.0);
      figure(
        t,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = line.withValues(alpha: 0.16 + near * 0.4),
      );
    }
    figure(now, Paint()..color = color);

    // Timing chart: one tick per frame, bunched where the move is slow.
    final chart = Paint()
      ..color = line.withValues(alpha: 0.8)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(left, chartY), Offset(left + span, chartY), chart);
    for (var i = 0; i <= frames; i++) {
      final x = left + span * eased(i / frames);
      final tall = i == 0 || i == frames;
      canvas.drawLine(
        Offset(x, chartY - (tall ? 9 : 5)),
        Offset(x, chartY + (tall ? 9 : 5)),
        chart,
      );
    }
    final head = left + span * eased(now);
    canvas.drawPath(
      Path()
        ..moveTo(head, chartY - 2)
        ..lineTo(head - 7, chartY - 14)
        ..lineTo(head + 7, chartY - 14)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Sheet old) =>
      old.curve != curve ||
      old.color != color ||
      old.line != line ||
      old.arc != arc;
}
