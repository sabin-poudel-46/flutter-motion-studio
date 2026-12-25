import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Puts a sheet of water over any widget.
///
/// Touches send out rings that bend the picture underneath and catch the light.
/// Rings from several fingers cross each other. The child stays interactive.
class WaterRipple extends StatefulWidget {
  /// Creates water over [child].
  const WaterRipple({
    super.key,
    required this.child,
    this.strength = 16,
    this.speed = 150,
    this.waveLength = 30,
    this.gloss = 0.7,
    this.moving = false,
    this.enabled = true,
  });

  /// What lies under the water.
  final Widget child;

  /// How far the picture is bent, in logical pixels.
  final double strength;

  /// How fast rings travel, in logical pixels per second.
  final double speed;

  /// Distance between crests.
  final double waveLength;

  /// Brightness of the light on the waves, from 0 to 1.
  final double gloss;

  /// Whether [child] animates. It is then captured again on every frame.
  final bool moving;

  /// Whether touches make rings.
  final bool enabled;

  @override
  State<WaterRipple> createState() => _WaterRippleState();
}

class _Drop {
  _Drop(this.at, this.force);
  final Offset at;
  final double force;
  double age = 0;
}

class _WaterRippleState extends State<WaterRipple>
    with MotionTickers, SceneClock {
  final List<_Drop> _drops = [];
  Uniforms? _uniforms;
  Offset? _last;

  static const _name = 'water_ripple';
  static const _life = 3.6;

  @override
  void initState() {
    super.initState();
    MotionShaders.load(_name).then((program) {
      if (!mounted || program == null || !MotionShaders.enabled) return;
      setState(() => _uniforms = Uniforms(program.fragmentShader()));
    });
  }

  @override
  bool get awake => _drops.isNotEmpty;

  @override
  void advance(double dt) {
    for (final d in _drops) {
      d.age += dt;
    }
    _drops.removeWhere((d) => d.age > _life);
  }

  @override
  void settle() => _drops.clear();

  void _touch(Offset at, double force) {
    if (!widget.enabled || still) return;
    _last = at;
    if (_drops.length == 8) _drops.removeAt(0);
    _drops.add(_Drop(at, force));
    wake();
  }

  @override
  void dispose() {
    _uniforms?.shader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) => _touch(e.localPosition, 1),
    onPointerMove: (e) {
      // A dragged finger leaves a wake of smaller rings.
      final last = _last;
      if (last == null || (e.localPosition - last).distance > 34) {
        _touch(e.localPosition, 0.42);
      }
    },
    child: CapturedChild(
      painter: _WaterPainter(this, widget, _uniforms),
      child: widget.child,
    ),
  );
}

class _WaterPainter extends CapturePainter {
  _WaterPainter(this.water, this.config, this.uniforms)
    : super(repaint: water.frame);

  final _WaterRippleState water;
  final WaterRipple config;
  final Uniforms? uniforms;

  @override
  bool get active => water._drops.isNotEmpty;

  @override
  bool get live => config.moving;

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final box = Offset.zero & size;
    final u = uniforms;
    if (u == null) {
      // Without shaders the rings lie on the picture instead of bending it.
      canvas
        ..drawImageRect(
          image,
          Offset.zero & Size(image.width + 0.0, image.height + 0.0),
          box,
          Paint(),
        )
        ..save()
        ..clipRect(box);
      for (final d in water._drops) {
        final fade = d.force * math.exp(-d.age * 1.4);
        for (var i = 0; i < 3; i++) {
          final r = d.age * config.speed - i * config.waveLength;
          if (r <= 0) continue;
          canvas.drawCircle(
            d.at,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = config.waveLength * 0.22
              ..color = Color.fromRGBO(
                255,
                255,
                255,
                0.4 * fade * config.gloss,
              ),
          );
        }
      }
      canvas.restore();
      return;
    }
    u
      ..rewind()
      ..pair(size.width, size.height)
      ..number(config.strength)
      ..number(config.speed)
      ..number(math.max(4, config.waveLength))
      ..number(config.gloss);
    for (var i = 0; i < 8; i++) {
      final d = i < water._drops.length ? water._drops[i] : null;
      u
        ..pair(d?.at.dx ?? 0, d?.at.dy ?? 0)
        ..pair(d?.age ?? 0, d?.force ?? 0);
    }
    u.image(0, image);
    canvas.drawRect(box, Paint()..shader = u.shader);
  }
}
