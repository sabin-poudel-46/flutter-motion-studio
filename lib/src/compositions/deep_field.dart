import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// A flight through the stars that ends at a ringed planet.
///
/// Stars stretch into lines, the ship slows, clouds of gas open up, and the sun
/// rises over the limb of a planet. Drag to look around: near things move more
/// than far ones.
class DeepField extends StatefulWidget {
  /// Creates a scene that fills its box.
  const DeepField({
    super.key,
    this.gasColor = const Color(0xFFE0567A),
    this.voidColor = const Color(0xFF3553C8),
    this.landColor = const Color(0xFF8C4A3C),
    this.bandColor = const Color(0xFFF2C48D),
    this.airColor = const Color(0xFF6FB2FF),
    this.stars = 420,
    this.speed = 1,
    this.replay,
    this.onArrived,
    this.child,
  });

  /// Colour of the bright gas.
  final Color gasColor;

  /// Colour of the thin gas.
  final Color voidColor;

  /// Darker colour of the planet.
  final Color landColor;

  /// Lighter colour of the planet and its ring.
  final Color bandColor;

  /// Colour of its air.
  final Color airColor;

  /// Number of stars that fly past.
  final int stars;

  /// Playback rate.
  final double speed;

  /// A new value flies from the start.
  final Object? replay;

  /// Called on arrival.
  final VoidCallback? onArrived;

  /// Shown on top.
  final Widget? child;

  @override
  State<DeepField> createState() => _DeepFieldState();
}

class _DeepFieldState extends State<DeepField>
    with MotionTickers, SceneClock, StoryClock {
  Offset _look = Offset.zero, _goal = Offset.zero;
  bool _held = false;

  @override
  double get pace => widget.speed;

  @override
  double get length => 9.5;

  @override
  bool get lingers => true;

  @override
  void arrived() => widget.onArrived?.call();

  @override
  void didUpdateWidget(DeepField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replay != widget.replay) restart();
    wake();
  }

  @override
  void advance(double dt) {
    super.advance(dt);
    if (!_held) _goal *= math.exp(-dt * 1.1);
    _look += (_goal - _look) * math.min(1, dt * 4);
  }

  /// Speed of the ship, from 1 while cruising to a slow drift.
  double get thrust => 1 - 0.985 * part(1.4, 4.6, Curves.easeInOutCubic);

  /// Distance flown, the sum of [thrust] over time.
  double get flown {
    final t = time;
    // Closed form of the area under an ease that is close to the one above.
    final fast = math.min(t, 1.4);
    final u = ((t - 1.4) / 3.2).clamp(0.0, 1.0);
    final slowing = 3.2 * (u - 0.985 * (u < 0.5 ? u * u * u * u : _tail(u)));
    return fast + slowing + math.max(0, t - 4.6) * 0.015;
  }

  static double _tail(double u) {
    final v = 1 - u;
    return u - 0.5 + v * v * v * v;
  }

  double get arrival => part(2.2, 8.2, Curves.easeOutCubic);

  Offset centre(Size size) => Offset(
    size.width * (0.62 + 0.75 * (1 - arrival)) - _look.dx * size.width * 0.16,
    size.height * (0.53 + 0.5 * (1 - arrival)) - _look.dy * size.height * 0.12,
  );

  double radius(Size size) =>
      size.shortestSide * 0.255 * (0.12 + 0.88 * arrival);

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanStart: (_) => _held = true,
    onPanUpdate: (d) {
      final next = _goal - d.delta / 150;
      _goal = Offset(next.dx.clamp(-1.2, 1.2), next.dy.clamp(-0.9, 0.9));
    },
    onPanEnd: (_) => _held = false,
    onPanCancel: () => _held = false,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ShaderCanvas(
          name: 'deep_field_sky',
          repaint: frame,
          uniforms: (u, size) => u
            ..pair(_look.dx, _look.dy)
            ..number(arrival + math.max(0, time - 8) * 0.004)
            ..number(0.12 + 0.88 * part(1.6, 5.4, Curves.easeInOutSine))
            ..color(widget.gasColor)
            ..color(widget.voidColor),
          fallback: _paintSky,
        ),
        RepaintBoundary(
          child: CustomPaint(painter: _StarPainter(this, widget, frame)),
        ),
        ShaderCanvas(
          name: 'deep_field_planet',
          repaint: frame,
          uniforms: (u, size) {
            final c = centre(size);
            u
              ..pair(c.dx, c.dy)
              ..number(math.max(1, radius(size)))
              ..number(time * 0.05)
              // The sun comes round from behind.
              ..number(-1.3 + 1.75 * part(4.2, 9, Curves.easeInOutSine))
              ..color(widget.landColor)
              ..color(widget.bandColor)
              ..color(widget.airColor);
          },
          fallback: _paintPlanet,
        ),
        ?widget.child,
      ],
    ),
  );

  void _paintSky(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..drawRect(box, Paint()..color = const Color(0xFF05060F))
      ..drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              widget.voidColor.withValues(alpha: 0),
              Color.lerp(
                widget.voidColor,
                widget.gasColor,
                0.5,
              )!.withValues(alpha: 0.35),
              widget.voidColor.withValues(alpha: 0),
            ],
          ).createShader(box),
      );
  }

  void _paintPlanet(Canvas canvas, Size size) {
    final c = centre(size), r = radius(size);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          c + Offset(r * 0.5, -r * 0.4),
          r * 1.6,
          [widget.bandColor, widget.landColor, const Color(0xFF07060C)],
          const [0, 0.45, 1],
        ),
    );
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-0.38)
      ..clipRect(Rect.fromLTRB(-r * 3, 0, r * 3, r * 3))
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: r * 3.7,
          height: r * 3.7 * 0.27,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.22
          ..color = widget.bandColor.withValues(alpha: 0.6),
      )
      ..restore();
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.scene, this.config, Listenable frame)
    : super(repaint: frame);
  final _DeepFieldState scene;
  final DeepField config;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final random = math.Random(3);
    final unit = size.shortestSide;
    final n = config.stars;
    final far = scene.flown * 0.62;
    final thrust = scene.thrust;
    final show = scene.part(0, 0.7);
    // Three thicknesses, each drawn in one go.
    final lines = [for (var i = 0; i < 6; i++) <double>[]];
    final c = size.center(Offset.zero);
    for (var i = 0; i < n; i++) {
      final a = random.nextDouble() * math.pi * 2;
      final d = 0.05 + 1.15 * math.sqrt(random.nextDouble());
      final z0 = random.nextDouble();
      final bright = random.nextDouble();
      final z = 1 - (z0 + far) % 1;
      if (z < 0.02) continue;
      // The tail reaches back to where the star was a moment ago.
      final back = z + 0.17 * thrust * thrust + 0.0006;
      final look = scene._look * (0.12 / z * 0.35 + 0.05) * unit;
      Offset at(double z) =>
          c + Offset(math.cos(a), math.sin(a)) * (d / z * unit * 0.26) - look;
      final head = at(z), tail = at(back);
      if (!size.contains(head) && !size.contains(tail)) continue;
      final glow = math.min(1, (1 - z) * 2.2) * (0.35 + 0.65 * bright);
      final level = glow < 0.34
          ? 0
          : glow < 0.67
          ? 1
          : 2;
      final list = lines[level + (bright > 0.72 ? 3 : 0)];
      // A point needs a little length to be drawn.
      final end = (head - tail).distance < 0.5
          ? head + const Offset(0.5, 0)
          : tail;
      list
        ..add(head.dx)
        ..add(head.dy)
        ..add(end.dx)
        ..add(end.dy);
    }
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].isEmpty) continue;
      final level = i % 3;
      final tone = i < 3
          ? const Color(0xFFEAF0FF)
          : Color.lerp(config.bandColor, const Color(0xFFFFFFFF), 0.4)!;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.fromList(lines[i]),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = unit / 330 * (0.75 + 0.7 * level)
          ..color = tone.withValues(alpha: show * (0.35 + 0.3 * level)),
      );
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.config != config;
}
