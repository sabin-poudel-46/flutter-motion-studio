import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';
import '../core/particles.dart';

/// Fireflies that fall into step with each other.
///
/// Each blinks at its own pace and nudges its rhythm towards those it can see,
/// as real ones do. From a random twinkle the meadow slowly begins to pulse as
/// one. A tap startles those nearby, and their answer spreads.
class Fireflies extends StatefulWidget {
  /// Creates a swarm over [child].
  const Fireflies({
    super.key,
    this.count = 90,
    this.color = const Color(0xFFE6F26B),
    this.harmony = 1,
    this.period = const Duration(milliseconds: 1500),
    this.glow = 46,
    this.speed = 1,
    this.child,
  });

  /// Number of fireflies.
  final int count;

  /// Colour of their light.
  final Color color;

  /// How readily they follow each other. Zero keeps them out of step.
  final double harmony;

  /// Typical time between flashes.
  final Duration period;

  /// Diameter of the light around a firefly.
  final double glow;

  /// Speed of flight and flashing.
  final double speed;

  /// The night behind them.
  final Widget? child;

  @override
  State<Fireflies> createState() => _FirefliesState();
}

class _FirefliesState extends State<Fireflies> with MotionTickers, SceneClock {
  final SmoothNoise _noise = SmoothNoise(21);
  late ParticlePool _halo, _core;
  late List<double> _phase, _rate, _depth, _flash;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _hatch();
  }

  void _hatch() {
    final random = math.Random(8);
    final n = widget.count;
    _halo = ParticlePool(n);
    _core = ParticlePool(n);
    _phase = [for (var i = 0; i < n; i++) random.nextDouble()];
    _rate = [for (var i = 0; i < n; i++) 0.9 + 0.2 * random.nextDouble()];
    _depth = [for (var i = 0; i < n; i++) 0.35 + 0.65 * random.nextDouble()];
    _flash = List.filled(n, 0);
    for (var i = 0; i < n; i++) {
      // Kept as fractions until the size is known. More of them low down.
      _halo
        ..x[i] = random.nextDouble()
        ..y[i] = 1 - 0.86 * math.pow(random.nextDouble(), 1.35);
    }
  }

  @override
  double get pace => widget.speed;

  @override
  void didUpdateWidget(Fireflies oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) _hatch();
    wake();
  }

  @override
  void advance(double dt) {
    final n = widget.count;
    final step = dt / math.max(0.1, widget.period.inMicroseconds / 1e6);
    for (var i = 0; i < n; i++) {
      _phase[i] += step * _rate[i];
      if (_phase[i] < 1) continue;
      _phase[i] -= 1;
      _flash[i] = 1;
      // Everyone who sees the flash moves a little closer to flashing too:
      // Mirollo and Strogatz showed that this always ends in unison.
      for (var j = 0; j < n; j++) {
        if (j == i) continue;
        final dx = (_halo.x[j] - _halo.x[i]) * _size.width;
        final dy = (_halo.y[j] - _halo.y[i]) * _size.height;
        final d2 = dx * dx + dy * dy;
        if (d2 > 26000) continue;
        final p = _phase[j];
        // Just after its own flash a firefly takes no notice.
        if (p < 0.14) continue;
        _phase[j] = math.min(
          1,
          p + 0.05 * widget.harmony * p * (1 - d2 / 26000),
        );
      }
    }
    final fade = math.exp(-dt * 3.4);
    for (var i = 0; i < n; i++) {
      _flash[i] *= fade;
      final a =
          _noise.at(
            _halo.x[i] * 2.4 + i * 0.37,
            _halo.y[i] * 2.4,
            time * 0.14,
          ) *
          9;
      final v = 0.02 * _depth[i] * dt;
      _halo.x[i] += math.cos(a) * v;
      _halo.y[i] += math.sin(a) * v * 0.8;
      if (_halo.x[i] < -0.05) _halo.x[i] = 1.05;
      if (_halo.x[i] > 1.05) _halo.x[i] = -0.05;
      _halo.y[i] = _halo.y[i].clamp(0.06, 1.0);
    }
  }

  @override
  void settle() {
    for (var i = 0; i < widget.count; i++) {
      _flash[i] = i % 3 == 0 ? 0.8 : 0.18;
    }
  }

  void _startle(Offset at) {
    for (var i = 0; i < widget.count; i++) {
      final d =
          (Offset(_halo.x[i] * _size.width, _halo.y[i] * _size.height) - at)
              .distance;
      if (d < 90) _phase[i] = 1 - 0.0022 * d;
    }
    wake();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _size = box.biggest;
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _startle(e.localPosition),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ?widget.child,
            ClipRect(
              child: RepaintBoundary(
                child: CustomPaint(painter: _GlowPainter(this, widget, frame)),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.swarm, this.config, Listenable frame)
    : super(repaint: frame);
  final _FirefliesState swarm;
  final Fireflies config;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = swarm._halo, core = swarm._core;
    final color = config.color.toARGB32();
    final hot = Color.lerp(
      config.color,
      const Color(0xFFFFFFFF),
      0.7,
    )!.toARGB32();
    // Fractions become pixels for the draw and go back afterwards.
    for (var i = 0; i < halo.count; i++) {
      final depth = swarm._depth[i];
      final f = swarm._flash[i];
      halo
        ..color[i] = color
        ..alpha[i] = (0.05 + 0.85 * f) * depth
        ..size[i] = config.glow * depth * (0.45 + 0.75 * f);
      core
        ..color[i] = hot
        ..alpha[i] = (0.2 + 0.8 * f) * depth
        ..size[i] = (1.6 + 2.2 * f) * depth * 1.4
        ..x[i] = halo.x[i] * size.width
        ..y[i] = halo.y[i] * size.height;
      halo.x[i] = core.x[i];
      halo.y[i] = core.y[i];
    }
    halo.draw(canvas, shape: ParticleShape.glow, blend: BlendMode.plus);
    core.draw(canvas, blend: BlendMode.plus);
    for (var i = 0; i < halo.count; i++) {
      halo.x[i] = core.x[i] / size.width;
      halo.y[i] = core.y[i] / size.height;
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => true;
}
