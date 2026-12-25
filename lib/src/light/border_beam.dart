import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// A spark that runs round the edge of its child and lights it from there.
///
/// Turn it on while something is working. It fades in and out without jumping,
/// and the light it throws on the surface moves with it.
class BorderBeam extends StatefulWidget {
  /// Creates a beam round [child].
  const BorderBeam({
    super.key,
    required this.child,
    this.active = true,
    this.radius = 24,
    this.colors = const [
      Color(0xFFFFE3B8),
      Color(0xFFFF9D5C),
      Color(0xFFE2486B),
    ],
    this.width = 2,
    this.glow = 14,
    this.length = 0.34,
    this.beams = 1,
    this.lap = const Duration(milliseconds: 3200),
  });

  /// What the beam runs round.
  final Widget child;

  /// Whether the beam is on.
  final bool active;

  /// Corner radius of [child].
  final double radius;

  /// Colours from the head of the beam to its tail.
  final List<Color> colors;

  /// Thickness of the line.
  final double width;

  /// Softness of the light round the head.
  final double glow;

  /// Length of the tail as a share of the way round.
  final double length;

  /// Number of beams, evenly spaced.
  final int beams;

  /// Time for one round.
  final Duration lap;

  @override
  State<BorderBeam> createState() => _BorderBeamState();
}

class _BorderBeamState extends State<BorderBeam>
    with MotionTickers, SceneClock {
  double _way = 0.12;
  late double _power = 0;

  @override
  bool get awake => widget.active || _power > 0;

  @override
  void didUpdateWidget(BorderBeam oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) {
    final lap = math.max(0.1, widget.lap.inMicroseconds / 1e6);
    _way = (_way + dt / lap) % 1;
    _power = (_power + (widget.active ? dt / 0.5 : -dt / 0.4)).clamp(0.0, 1.0);
  }

  @override
  void settle() => _power = widget.active ? 1 : 0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _BeamPainter(this, widget, frame),
    child: widget.child,
  );
}

class _BeamPainter extends CustomPainter {
  _BeamPainter(this.beam, this.config, Listenable frame)
    : super(repaint: frame);
  final _BorderBeamState beam;
  final BorderBeam config;

  @override
  void paint(Canvas canvas, Size size) {
    final power = Curves.easeOut.transform(beam._power);
    if (power == 0 || size.isEmpty) return;
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(math.min(config.radius, size.shortestSide / 2)),
    );
    final path = Path()..addRRect(box);
    final metric = path.computeMetrics().first;
    final total = metric.length;
    Color shade(double t) {
      final s = t.clamp(0.0, 1.0) * (config.colors.length - 1);
      final i = math.min(s.floor(), config.colors.length - 1);
      return Color.lerp(
        config.colors[i],
        config.colors[math.min(i + 1, config.colors.length - 1)],
        s - i,
      )!;
    }

    // A faint line all the way round, so that the edge never quite goes out.
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, config.width * 0.5)
        ..color = shade(0.6).withValues(alpha: 0.18 * power),
    );
    for (var b = 0; b < config.beams; b++) {
      final head = (beam._way + b / config.beams) % 1 * total;
      final at = metric.getTangentForOffset(head)!.position;
      final reach = size.shortestSide * 0.75;
      canvas
        ..save()
        ..clipRRect(box)
        ..drawCircle(
          at,
          reach,
          Paint()
            ..shader = ui.Gradient.radial(
              at,
              reach,
              [
                shade(0.4).withValues(alpha: 0.3 * power),
                shade(0.7).withValues(alpha: 0.08 * power),
                shade(1).withValues(alpha: 0),
              ],
              const [0, 0.4, 1],
            ),
        )
        ..restore();
      const parts = 34;
      final tail = config.length * total;
      final step = tail / parts;
      for (final soft in const [true, false]) {
        for (var i = soft ? parts ~/ 2 : parts - 1; i >= 0; i--) {
          final t = i / parts;
          final to = head - i * step, from = to - step * 1.15;
          final strength = math.pow(1 - t, soft ? 2.4 : 1.6) * power;
          final line = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = config.width * (soft ? 2.4 : 1) * (1 - 0.4 * t)
            ..color = shade(t).withValues(alpha: strength * (soft ? 0.34 : 1));
          if (soft) {
            line.maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              config.glow * 0.5 * (1 - 0.5 * t),
            );
            // Few, overlapping pieces: each blur is a pass of its own.
            if (i % 4 != 0) continue;
          }
          final span = soft ? step * 3.4 : 0.0;
          void piece(double a, double b) =>
              canvas.drawPath(metric.extractPath(a, b), line);
          final a = from - span;
          if (to <= 0) {
            piece(a + total, to + total);
          } else if (a < 0) {
            piece(a + total, total);
            piece(0, to);
          } else {
            piece(a, to);
          }
        }
      }
      canvas.drawCircle(
        at,
        config.width * 1.1,
        Paint()
          ..color = shade(0).withValues(alpha: power)
          ..maskFilter = MaskFilter.blur(BlurStyle.solid, config.glow * 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(_BeamPainter old) => old.config != config;
}
