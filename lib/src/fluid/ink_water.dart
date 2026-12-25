import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Ink that blooms in still water.
///
/// Every touch lets a drop fall. It opens into curls and filaments, mixes with
/// its neighbours as real ink does, darkening instead of glowing, and thins
/// out.
class InkWater extends StatefulWidget {
  /// Creates a tank of water that fills its box.
  const InkWater({
    super.key,
    this.inks = const [
      Color(0xFF1B3A8C),
      Color(0xFFC72C48),
      Color(0xFF11806A),
      Color(0xFFE08A1E),
    ],
    this.waterColor = const Color(0xFFF5F3EC),
    this.spread = 0.42,
    this.swirl = 1,
    this.speed = 1,
    this.lifetime = const Duration(seconds: 14),
    this.initialDrops = const [Offset(0.36, 0.36), Offset(0.66, 0.6)],
    this.child,
  });

  /// Colours of successive drops.
  final List<Color> inks;

  /// Colour of clear water.
  final Color waterColor;

  /// Size of an opened drop as a fraction of the shorter side.
  final double spread;

  /// How strongly the ink curls, from 0 to about 1.5.
  final double swirl;

  /// Speed of the bloom.
  final double speed;

  /// Time until a drop has dissolved.
  final Duration lifetime;

  /// Drops that fall by themselves at the start, as fractions of the size.
  final List<Offset> initialDrops;

  /// Content over the water.
  final Widget? child;

  @override
  State<InkWater> createState() => _InkWaterState();
}

class _InkDrop {
  _InkDrop(this.at, this.color, this.seed, this.age);
  final Offset at;
  final Color color;
  final double seed;
  double age;
}

class _InkWaterState extends State<InkWater> with MotionTickers, SceneClock {
  final List<_InkDrop> _drops = [];
  int _count = 0;
  Size _size = Size.zero;

  double get _life => widget.lifetime.inMicroseconds / 1e6;

  @override
  double get pace => widget.speed;

  @override
  bool get awake => _drops.isNotEmpty;

  void _start(Size size) {
    if (!_size.isEmpty) return;
    _size = size;
    for (final (i, at) in widget.initialDrops.indexed) {
      _add(Offset(at.dx * size.width, at.dy * size.height), -0.55 * i);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) wake();
    });
  }

  void _add(Offset at, [double age = 0]) {
    if (_drops.length == 7) _drops.removeAt(0);
    _drops.add(
      _InkDrop(
        at,
        widget.inks[_count % widget.inks.length],
        2.0 + (_count * 2.618) % 9,
        age,
      ),
    );
    _count++;
  }

  @override
  void advance(double dt) {
    for (final d in _drops) {
      d.age += dt;
    }
    _drops.removeWhere((d) => d.age > _life);
  }

  @override
  void settle() {
    for (final d in _drops) {
      d.age = 2.6;
    }
  }

  /// Fades over the last third of a drop's life.
  double _strength(_InkDrop d) =>
      ((_life - d.age) / (_life * 0.35)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _start(box.biggest);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          _add(e.localPosition);
          wake();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ShaderCanvas(
              name: 'ink_water',
              repaint: frame,
              uniforms: (u, size) {
                u
                  ..number(time)
                  ..number(math.max(0.05, widget.spread))
                  ..number(widget.swirl)
                  ..color(widget.waterColor);
                for (var i = 0; i < 7; i++) {
                  final d = i < _drops.length ? _drops[i] : null;
                  u
                    ..pair(d?.at.dx ?? 0, d?.at.dy ?? 0)
                    ..pair(math.max(0, d?.age ?? 0), d?.seed ?? 0);
                }
                for (var i = 0; i < 7; i++) {
                  final d = i < _drops.length ? _drops[i] : null;
                  u
                    ..color(d?.color ?? const Color(0xFFFFFFFF))
                    ..number(d == null ? 0 : _strength(d));
                }
              },
              fallback: _paintSoft,
            ),
            ?widget.child,
          ],
        ),
      );
    },
  );

  /// Round clouds, multiplied so that they still mix like ink.
  void _paintSoft(Canvas canvas, Size size) {
    canvas.drawColor(widget.waterColor, BlendMode.src);
    for (final d in _drops) {
      final grow = 1 - math.exp(-math.max(0, d.age) * 0.75);
      final r = widget.spread * size.shortestSide * (0.12 + grow);
      canvas.drawCircle(
        d.at,
        r,
        Paint()
          ..blendMode = BlendMode.multiply
          ..shader = RadialGradient(
            colors: [
              Color.lerp(const Color(0xFFFFFFFF), d.color, 0.8 * _strength(d))!,
              const Color(0xFFFFFFFF),
            ],
          ).createShader(Rect.fromCircle(center: d.at, radius: r)),
      );
    }
  }
}
