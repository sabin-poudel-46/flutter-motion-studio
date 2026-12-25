import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';
import '../core/particles.dart';
import '../core/shading.dart';

/// Shafts of light that fall through a canopy, with dust turning in them.
///
/// Only adds light: lay it over any picture or colour through [child].
class LightShafts extends StatefulWidget {
  /// Creates light over [child].
  const LightShafts({
    super.key,
    required this.child,
    this.source = const Alignment(-0.7, -1.35),
    this.color = const Color(0xFFFFE2A3),
    this.intensity = 0.9,
    this.beams = 5,
    this.length = 1.15,
    this.dust = 70,
    this.speed = 1,
  });

  /// What the light falls on.
  final Widget child;

  /// Where the light comes from. May lie outside the box.
  final Alignment source;

  /// Colour of the light.
  final Color color;

  /// Brightness, from 0 to about 1.5.
  final double intensity;

  /// How finely the light is divided.
  final double beams;

  /// Reach of the light as a multiple of the shorter side.
  final double length;

  /// Number of specks in the air.
  final int dust;

  /// Speed at which gaps and dust move.
  final double speed;

  @override
  State<LightShafts> createState() => _LightShaftsState();
}

class _LightShaftsState extends State<LightShafts>
    with MotionTickers, SceneClock {
  final SmoothNoise _noise = SmoothNoise(6);
  late ParticlePool _dust;
  late List<double> _depth;

  @override
  void initState() {
    super.initState();
    _scatter();
  }

  void _scatter() {
    final random = math.Random(31);
    _dust = ParticlePool(widget.dust);
    _depth = [
      for (var i = 0; i < widget.dust; i++) 0.3 + 0.7 * random.nextDouble(),
    ];
    for (var i = 0; i < widget.dust; i++) {
      // vx and vy hold home positions as fractions; x and y are for drawing.
      _dust
        ..vx[i] = random.nextDouble()
        ..vy[i] = random.nextDouble();
    }
  }

  @override
  double get pace => widget.speed;

  @override
  bool get awake => widget.speed > 0;

  @override
  void didUpdateWidget(LightShafts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dust != widget.dust) _scatter();
    wake();
  }

  @override
  void advance(double dt) {
    for (var i = 0; i < _dust.count; i++) {
      final a =
          _noise.at(_dust.vx[i] * 3, _dust.vy[i] * 3, time * 0.08 + i) * 8;
      final v = 0.012 * _depth[i] * dt;
      _dust.vx[i] = (_dust.vx[i] + math.cos(a) * v + 0.003 * dt) % 1;
      _dust.vy[i] = (_dust.vy[i] + math.sin(a) * v + 0.004 * dt) % 1;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      IgnorePointer(
        child: ExcludeSemantics(
          child: ShaderCanvas(
            name: 'light_shafts',
            repaint: frame,
            uniforms: (u, size) => u
              ..number(time + 12)
              ..pair((widget.source.x + 1) / 2, (widget.source.y + 1) / 2)
              ..number(widget.intensity)
              ..number(widget.beams)
              ..number(math.max(0.1, widget.length))
              ..color(widget.color),
            fallback: _paintGlow,
          ),
        ),
      ),
      IgnorePointer(
        child: ClipRect(
          child: RepaintBoundary(
            child: CustomPaint(painter: _DustPainter(this, widget, frame)),
          ),
        ),
      ),
    ],
  );

  /// One soft pool of light, for devices without shaders.
  void _paintGlow(Canvas canvas, Size size) {
    final centre = widget.source.alongSize(size);
    final r = size.shortestSide * widget.length * 1.4;
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            widget.color.withValues(
              alpha: (0.6 * widget.intensity).clamp(0.0, 1.0),
            ),
            widget.color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: centre, radius: r)),
    );
  }
}

class _DustPainter extends CustomPainter {
  _DustPainter(this.air, this.config, Listenable frame) : super(repaint: frame);
  final _LightShaftsState air;
  final LightShafts config;

  @override
  void paint(Canvas canvas, Size size) {
    final dust = air._dust;
    final from = config.source.alongSize(size);
    final reach = config.length * size.shortestSide;
    final color = Color.lerp(
      config.color,
      const Color(0xFFFFFFFF),
      0.5,
    )!.toARGB32();
    for (var i = 0; i < dust.count; i++) {
      final depth = air._depth[i];
      final x = dust.x[i] = dust.vx[i] * size.width;
      final y = dust.y[i] = dust.vy[i] * size.height;
      final dx = (x - from.dx) / reach, dy = (y - from.dy) / reach;
      // Specks flash as they turn, and only light makes them visible.
      final turn = 0.5 + 0.5 * math.sin(air.time * (0.7 + depth) + i * 2.4);
      dust
        ..color[i] = color
        ..size[i] = 1.2 + 3.2 * depth * depth
        ..alpha[i] =
            math.exp(-(dx * dx + dy * dy) * 0.9) *
            config.intensity *
            (0.15 + 0.85 * turn * turn) *
            0.8;
    }
    dust.draw(canvas, shape: ParticleShape.glow, blend: BlendMode.plus);
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.config != config;
}
