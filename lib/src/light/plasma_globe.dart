import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';

/// A glass ball full of small lightning that reaches for your finger.
///
/// Threads wander over the inside of the glass by themselves. Touch it and they
/// gather into one bright bolt under each finger.
class PlasmaGlobe extends StatefulWidget {
  /// Creates a globe that fits its box.
  const PlasmaGlobe({
    super.key,
    this.threads = 11,
    this.coreColor = const Color(0xFFFFE9DC),
    this.threadColor = const Color(0xFFFF7DB0),
    this.hazeColor = const Color(0xFF6A4DFF),
    this.intensity = 1,
    this.speed = 1,
    this.semanticLabel = 'Plasma globe',
  });

  /// Number of threads.
  final int threads;

  /// Colour at the heart of a bolt.
  final Color coreColor;

  /// Colour of a thread.
  final Color threadColor;

  /// Colour of the light in the gas around it.
  final Color hazeColor;

  /// Brightness, from 0 to about 1.5.
  final double intensity;

  /// How restless the threads are.
  final double speed;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<PlasmaGlobe> createState() => _PlasmaGlobeState();
}

class _PlasmaGlobeState extends State<PlasmaGlobe>
    with MotionTickers, SceneClock {
  final SmoothNoise _noise = SmoothNoise(33);
  final Map<int, Offset> _fingers = {};
  late List<Offset> _ends;
  late List<double> _heat;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _light();
  }

  void _light() {
    _ends = [for (var i = 0; i < widget.threads; i++) _roam(i)];
    _heat = List.filled(widget.threads, 0);
  }

  /// Where thread [i] would like to be, on a unit disc.
  Offset _roam(int i) {
    final a =
        i * 2.39996 + _noise.at(i * 5.3, 1.7, time * 0.12) * 3.2 + time * 0.05;
    final r = 0.72 + 0.28 * _noise.at(i * 3.1 + 9, 4.2, time * 0.16).abs() * 2;
    return Offset.fromDirection(a, r.clamp(0.5, 0.98));
  }

  @override
  double get pace => widget.speed;

  @override
  bool get awake => widget.speed > 0;

  @override
  void didUpdateWidget(PlasmaGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.threads != widget.threads) _light();
    wake();
  }

  static double radiusFor(Size size) => size.shortestSide * 0.4;

  @override
  void advance(double dt) {
    final fingers = _fingers.values.toList();
    for (var i = 0; i < _ends.length; i++) {
      var goal = _roam(i);
      var hot = 0.0;
      if (fingers.isNotEmpty) {
        final f =
            (fingers[i % fingers.length] - _size.center(Offset.zero)) /
            radiusFor(_size);
        final at = f.distance > 0.97 ? f / f.distance * 0.97 : f;
        // Most threads answer; a few keep roaming, or the ball looks dead.
        if (i % 4 != 3) {
          goal = at + _roam(i) * 0.05;
          hot = 1;
        }
      }
      _ends[i] += (goal - _ends[i]) * math.min(1, dt * (hot > 0 ? 11 : 4));
      _heat[i] += (hot - _heat[i]) * math.min(1, dt * 7);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _size = box.biggest;
      return Semantics(
        label: widget.semanticLabel,
        image: true,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _fingers[e.pointer] = e.localPosition,
          onPointerMove: (e) => _fingers[e.pointer] = e.localPosition,
          onPointerUp: (e) => _fingers.remove(e.pointer),
          onPointerCancel: (e) => _fingers.remove(e.pointer),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _PlasmaPainter(this, widget, frame),
            ),
          ),
        ),
      );
    },
  );
}

class _PlasmaPainter extends CustomPainter {
  _PlasmaPainter(this.globe, this.config, Listenable frame)
    : super(repaint: frame);
  final _PlasmaGlobeState globe;
  final PlasmaGlobe config;

  @override
  void paint(Canvas canvas, Size size) {
    final r = _PlasmaGlobeState.radiusFor(size);
    final c = size.center(Offset.zero);
    final ball = Rect.fromCircle(center: c, radius: r);
    final power = config.intensity.clamp(0.0, 1.6);
    final flicker = 0.93 + 0.07 * globe._noise.at(globe.time * 3, 0.5);

    // Glow in the room, then the gas inside the glass.
    canvas
      ..drawCircle(
        c,
        r * 1.55,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r * 1.55,
            [
              config.hazeColor.withValues(alpha: (0.2 * power).clamp(0, 1)),
              config.hazeColor.withValues(alpha: 0),
            ],
            const [0.5, 1],
          ),
      )
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r,
            [
              Color.lerp(config.hazeColor, const Color(0xFF07060F), 0.35)!,
              Color.lerp(config.hazeColor, const Color(0xFF07060F), 0.8)!,
              Color.lerp(config.hazeColor, const Color(0xFF07060F), 0.92)!,
            ],
            const [0, 0.45, 1],
          ),
      )
      ..save()
      ..clipPath(Path()..addOval(ball));

    // Threads under a finger share one pool of light instead of adding up.
    final gathered = math.max(1, globe._heat.where((h) => h > 0.3).length);
    final fine = Path(), hot = Path(), all = Path();
    for (var i = 0; i < globe._ends.length; i++) {
      final end = c + globe._ends[i] * r;
      _bolt(all, c, end, r, i, 0);
      _bolt(globe._heat[i] > 0.45 ? hot : fine, c, end, r, i, 0);
      // A twig splits off on the way and loses the race to the glass.
      final fork = 0.45 + 0.2 * globe._noise.at(i * 2.2, 7);
      final root = _along(c, end, r, i, fork);
      final way = globe._ends[i];
      final turn = i.isEven ? 0.55 : -0.55;
      final tip =
          root +
          Offset.fromDirection(way.direction + turn, r * way.distance * 0.32);
      _bolt(fine, root, tip, r, i + 40, 1);
      // Where a thread meets the glass it spreads into a small pool of light.
      final pool = r * (0.1 + 0.16 * globe._heat[i]);
      canvas.drawCircle(
        end,
        pool,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(end, pool, [
            config.threadColor.withValues(
              alpha:
                  (0.4 *
                          (1 -
                              globe._heat[i] *
                                  (1 - 1.8 / gathered).clamp(0, 1)) *
                          power)
                      .clamp(0, 1),
            ),
            config.threadColor.withValues(alpha: 0),
          ]),
      );
    }
    Paint stroke(Color color, double alpha, double width, [double blur = 0]) =>
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..blendMode = BlendMode.plus
          ..strokeWidth = width
          ..color = color.withValues(alpha: (alpha * power).clamp(0.0, 1.0))
          ..maskFilter = blur == 0
              ? null
              : MaskFilter.blur(BlurStyle.normal, blur);
    canvas
      ..drawPath(
        all,
        stroke(config.hazeColor, 0.6 * flicker, r * 0.06, r * 0.05),
      )
      ..drawPath(hot, stroke(config.threadColor, 0.7, r * 0.05, r * 0.025))
      ..drawPath(fine, stroke(config.threadColor, 0.75 * flicker, r * 0.0095))
      ..drawPath(fine, stroke(config.coreColor, 0.6 * flicker, r * 0.004))
      ..drawPath(hot, stroke(config.threadColor, 0.8, r * 0.018))
      ..drawPath(hot, stroke(config.coreColor, 1, r * 0.009))
      ..restore();

    // The electrode in the middle.
    canvas
      ..drawCircle(
        c,
        r * 0.24,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            c,
            r * 0.24,
            [
              config.coreColor.withValues(alpha: (0.85 * power).clamp(0, 1)),
              config.threadColor.withValues(alpha: (0.35 * power).clamp(0, 1)),
              config.threadColor.withValues(alpha: 0),
            ],
            const [0, 0.42, 1],
          ),
      )
      ..drawCircle(
        c,
        r * 0.085,
        Paint()
          ..shader = ui.Gradient.radial(
            c - Offset(r * 0.03, r * 0.03),
            r * 0.12,
            [
              const Color(0xFFFFFFFF),
              config.coreColor,
              Color.lerp(config.threadColor, const Color(0xFF1B1024), 0.4)!,
            ],
            const [0, 0.4, 1],
          ),
      );

    // Glass: a bright rim, a window at the upper left, bounce at the lower
    // right.
    canvas
      ..drawCircle(
        c,
        r * 0.995,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.02
          ..shader = ui.Gradient.linear(
            ball.topLeft,
            ball.bottomRight,
            [
              const Color(0xB3FFFFFF),
              const Color(0x1FFFFFFF),
              config.hazeColor.withValues(alpha: 0.8),
            ],
            const [0.1, 0.5, 0.9],
          ),
      )
      ..drawPath(
        Path()..addArc(ball.deflate(r * 0.09), math.pi * 1.06, 0.85),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.055
          ..color = const Color(0x59FFFFFF)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.02),
      );
  }

  /// Point at [t] along the bolt from [a] to [b].
  Offset _along(Offset a, Offset b, double r, int id, double t) {
    final d = b - a;
    final side = Offset(-d.dy, d.dx) / math.max(1, d.distance);
    // Free in the middle, tied at both ends.
    final slack = math.sin(t * math.pi);
    final time = globe.time;
    final sway =
        globe._noise.at(t * 2.1 - time * 0.7, id * 7.7, time * 0.5) * 0.24 +
        globe._noise.at(t * 6.5 - time * 1.9, id * 3.3 + 50, time) * 0.055 +
        globe._noise.at(t * 17 - time * 3.4, id * 1.9 + 90, time * 1.6) * 0.02;
    return a + d * t + side * (sway * slack * math.min(r, d.distance * 1.1));
  }

  void _bolt(Path path, Offset a, Offset b, double r, int id, int level) {
    final steps = level == 0 ? 46 : 18;
    path.moveTo(a.dx, a.dy);
    for (var i = 1; i <= steps; i++) {
      final p = _along(a, b, r, id, i / steps);
      path.lineTo(p.dx, p.dy);
    }
  }

  @override
  bool shouldRepaint(_PlasmaPainter old) => old.config != config;
}
