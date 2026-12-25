import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../backdrops/light_shafts.dart';
import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';
import '../core/particles.dart';

/// A valley from the last hour of night to full morning.
///
/// Stars go out, the sky warms, the sun clears the ridge and sends light across
/// the mist, and a flock crosses. Drag to look around: every ridge has its own
/// distance. Give [replay] a new value to start again.
class Daybreak extends StatefulWidget {
  /// Creates a scene that fills its box.
  const Daybreak({
    super.key,
    this.night = const [
      Color(0xFF0A1030),
      Color(0xFF1C2654),
      Color(0xFF3C4274),
    ],
    this.dawn = const [Color(0xFF35457F), Color(0xFFD9758A), Color(0xFFFFB874)],
    this.day = const [Color(0xFF5FA9DA), Color(0xFFAEDBE6), Color(0xFFFFF0CC)],
    this.landColor = const Color(0xFF14384A),
    this.mist = 1,
    this.speed = 1,
    this.replay,
    this.onArrived,
    this.child,
  });

  /// Sky before sunrise, from the top to the horizon. Three colours.
  final List<Color> night;

  /// Sky at sunrise.
  final List<Color> dawn;

  /// Sky in the morning.
  final List<Color> day;

  /// Colour of the nearest ridge. Farther ones fade into the sky.
  final Color landColor;

  /// Amount of mist, from 0 to about 1.5.
  final double mist;

  /// Playback rate.
  final double speed;

  /// A new value plays the scene from the start.
  final Object? replay;

  /// Called when the morning has come.
  final VoidCallback? onArrived;

  /// Shown on top.
  final Widget? child;

  @override
  State<Daybreak> createState() => _DaybreakState();
}

class _DaybreakState extends State<Daybreak>
    with MotionTickers, SceneClock, StoryClock {
  Offset _look = Offset.zero, _goal = Offset.zero;
  bool _held = false;
  Alignment _sun = Alignment.center;

  @override
  double get pace => widget.speed;

  @override
  double get length => 9.5;

  @override
  bool get lingers => true;

  @override
  void arrived() => widget.onArrived?.call();

  @override
  void didUpdateWidget(Daybreak oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replay != widget.replay) restart();
    wake();
  }

  @override
  void advance(double dt) {
    super.advance(dt);
    if (!_held) _goal *= math.exp(-dt * 1.4);
    _look += (_goal - _look) * math.min(1, dt * 5);
    final u = part(0.6, 8.6, Curves.easeOutSine);
    _sun = Alignment(0.3 - _look.dx * 0.03, 0.42 - 0.84 * u - _look.dy * 0.03);
  }

  @override
  void settle() {
    super.settle();
    _sun = const Alignment(0.3, -0.42);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanStart: (_) => _held = true,
    onPanUpdate: (d) {
      final next = _goal + d.delta / 130;
      _goal = Offset(next.dx.clamp(-1.0, 1.0), next.dy.clamp(-0.6, 0.6));
    },
    onPanEnd: (_) => _held = false,
    onPanCancel: () => _held = false,
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _ValleyPainter(this, widget, frame)),
        ),
        AnimatedBuilder(
          animation: frame,
          builder: (context, _) => LightShafts(
            source: _sun,
            color: Color.lerp(
              widget.dawn.last,
              const Color(0xFFFFFFFF),
              0.35 + 0.6 * part(4.5, 8),
            )!,
            intensity: 0.62 * part(4.7, 6.6) * (1 - 0.5 * part(7.4, 9.5)),
            beams: 4,
            length: 1.5,
            dust: 36,
            child: const SizedBox.expand(),
          ),
        ),
        ?widget.child,
      ],
    ),
  );
}

class _ValleyPainter extends CustomPainter {
  _ValleyPainter(this.scene, this.config, Listenable frame)
    : super(repaint: frame);
  final _DaybreakState scene;
  final Daybreak config;

  static const _layers = 6;
  final List<Path> _ridges = [];
  final ParticlePool _stars = ParticlePool(110);
  Size? _built;

  void _build(Size size) {
    _built = size;
    _ridges.clear();
    final noise = SmoothNoise(41);
    final random = math.Random(6);
    for (var i = 0; i < _stars.count; i++) {
      _stars
        ..x[i] = random.nextDouble() * size.width
        ..y[i] = math.pow(random.nextDouble(), 1.3) * size.height * 0.62
        ..size[i] = 1 + 1.8 * math.pow(random.nextDouble(), 3)
        ..vx[i] = random.nextDouble() * 6
        ..color[i] = 0xFFFFFFFF;
    }
    final unit = size.shortestSide;
    for (var layer = 0; layer < _layers; layer++) {
      final k = layer / (_layers - 1);
      // Wider than the picture, so that nothing ends when you look around.
      final from = -unit * 0.3, to = size.width + unit * 0.3;
      final path = Path()..moveTo(from, size.height * 1.4);
      final base = size.height * (0.56 + 0.4 * math.pow(k, 1.15));
      final tall = unit * (0.24 - 0.09 * k);
      double ridge(double x) {
        final u = x / unit;
        final broad = noise.at(u * (1.5 + k) + layer * 9.3, layer * 3.1);
        final rough = noise.at(u * 6.5 + layer * 5, layer * 7.7 + 40);
        // Far mountains have sharp crests, near hills are round.
        final crest = 1 - (broad * 1.7).abs();
        return base -
            tall * (crest * (1 - k) + (broad + 0.4) * k + rough * 0.16);
      }

      if (layer < _layers - 2) {
        for (var x = from; x <= to; x += 3) {
          path.lineTo(x, ridge(x));
        }
      } else {
        // The near ridges carry firs.
        final size0 = unit * (layer == _layers - 1 ? 0.13 : 0.055);
        var x = from;
        while (x < to) {
          final wood = noise.at(x / unit * 3 + layer * 4, 77);
          // Trees stand in groves: taller in the middle, bare ground between.
          final grove = ((wood + 0.12) * 3.2).clamp(0.0, 1.0);
          final big = math.pow(random.nextDouble(), 1.6);
          final w = size0 * (0.2 + 0.26 * big);
          if (grove > 0 && random.nextDouble() < 0.35 + grove) {
            final h = size0 * (0.35 + 0.35 * grove + 0.85 * big);
            final y = ridge(x + w / 2) + size0 * 0.12;
            const tiers = 5;
            for (var t = 0; t < tiers; t++) {
              final s = t / tiers;
              path
                ..lineTo(x + w / 2 * (0.15 + 0.85 * s), y - h * s)
                ..lineTo(x + w / 2 * (0.32 + 0.62 * s), y - h * (s + 0.06));
            }
            path.lineTo(x + w / 2, y - h);
            for (var t = tiers - 1; t >= 0; t--) {
              final s = t / tiers;
              path
                ..lineTo(x + w - w / 2 * (0.32 + 0.62 * s), y - h * (s + 0.06))
                ..lineTo(x + w - w / 2 * (0.15 + 0.85 * s), y - h * s);
            }
          } else {
            path.lineTo(x + w, ridge(x + w));
          }
          x += w * (0.62 + 0.5 * random.nextDouble());
        }
      }
      _ridges.add(
        path
          ..lineTo(to, size.height * 1.4)
          ..close(),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_built != size) _build(size);
    final box = Offset.zero & size;
    final unit = size.shortestSide;
    final warm = scene.part(0.8, 4.4, Curves.easeInOutSine);
    final bright = scene.part(4.2, 9.2, Curves.easeInOutSine);
    Color sky(int i) => Color.lerp(
      Color.lerp(config.night[i], config.dawn[i], warm),
      config.day[i],
      bright,
    )!;
    canvas
      ..clipRect(box)
      ..drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, size.height * 0.72),
            [sky(0), sky(1), sky(2)],
            const [0, 0.55, 1],
          ),
      );
    final dark = 1 - scene.part(1.2, 4.6);
    if (dark > 0) {
      for (var i = 0; i < _stars.count; i++) {
        final blink = 0.65 + 0.35 * math.sin(scene.time * 2.1 + _stars.vx[i]);
        // The faintest go first, those near the horizon before the rest.
        final height = 1 - _stars.y[i] / size.height;
        _stars.alpha[i] =
            (dark * 1.8 - 0.8 + height * 0.8 * dark).clamp(0, 1) *
            blink *
            0.9; //
      }
      _stars.draw(canvas);
    }

    final sun = scene._sun.alongSize(size);
    final risen = scene.part(1.2, 5);
    final glow = unit * (0.6 + 0.65 * risen);
    canvas
      ..drawCircle(
        sun,
        glow,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            sun,
            glow,
            [
              config.dawn[2].withValues(
                alpha: 0.72 * risen * (1 - 0.5 * bright),
              ),
              config.dawn[1].withValues(
                alpha: 0.26 * risen * (1 - 0.6 * bright),
              ),
              config.dawn[1].withValues(alpha: 0),
            ],
            const [0, 0.42, 1],
          ),
      )
      ..drawCircle(
        sun,
        unit * 0.082,
        Paint()
          ..shader = ui.Gradient.radial(sun, unit * 0.082, [
            const Color(0xFFFFFFFF),
            Color.lerp(
              config.dawn[2],
              const Color(0xFFFFFFFF),
              0.6 + 0.4 * bright,
            )!,
          ])
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
      );

    for (var layer = 0; layer < _layers; layer++) {
      final k = layer / (_layers - 1);
      final near = 0.12 + math.pow(k, 1.6) * 1.0;
      final shift = Offset(
        -scene._look.dx * unit * 0.24 * near,
        -scene._look.dy * unit * 0.12 * near,
      );
      if (layer == 2) _flock(canvas, size);
      final air = Color.lerp(sky(2), sky(1), 0.35)!;
      final deep = Color.lerp(
        Color.lerp(config.landColor, config.night[0], 0.62 * (1 - warm))!,
        config.dawn[1],
        0.14 * warm * (1 - bright) * (1 - k),
      )!;
      final tone = Color.lerp(air, deep, 0.2 + 0.8 * math.pow(k, 0.8))!;
      canvas
        ..save()
        ..translate(shift.dx, shift.dy)
        ..drawPath(_ridges[layer], Paint()..color = tone)
        ..restore();
      if (layer < _layers - 1 && config.mist > 0) {
        _mist(canvas, size, layer, shift, air, warm);
      }
    }
  }

  /// Banks of mist that lie in the valley behind the next ridge.
  void _mist(
    Canvas canvas,
    Size size,
    int layer,
    Offset shift,
    Color air,
    double warm,
  ) {
    final unit = size.shortestSide;
    final k = layer / (_layers - 1);
    final y =
        size.height * (0.6 + 0.4 * math.pow(k, 1.15)) +
        shift.dy -
        // It lifts as the ground warms.
        unit * 0.05 * scene.part(4, 9.5);
    final thick =
        config.mist *
        (0.5 + 0.35 * math.sin(warm * math.pi)) *
        (1 - 0.5 * scene.part(5.5, 9.5)); //
    final tone = Color.lerp(air, const Color(0xFFFFFFFF), 0.3 + 0.25 * warm)!;
    canvas.drawRect(
      Rect.fromLTRB(0, y - unit * 0.16, size.width, y + unit * 0.12),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, y - unit * 0.16),
          Offset(0, y + unit * 0.12),
          [
            tone.withValues(alpha: 0),
            tone.withValues(alpha: (0.42 * thick).clamp(0, 1)),
          ],
        ),
    );
    for (var i = 0; i < 3; i++) {
      final wide = unit * (0.44 + 0.2 * ((i * 7 + layer * 3) % 4) / 3);
      final span = size.width + wide * 2;
      final speed = unit * (0.012 + 0.016 * k) * (i.isEven ? 1 : 0.7);
      final x =
          (scene.time * speed + (i * 0.37 + layer * 0.23) * span) % span -
          wide +
          shift.dx;
      canvas
        ..save()
        ..translate(x, y - unit * 0.035 * (i - 1))
        ..scale(1, 0.17)
        ..drawCircle(
          Offset.zero,
          wide,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              wide,
              [
                tone.withValues(alpha: (0.6 * thick).clamp(0, 1)),
                tone.withValues(alpha: (0.25 * thick).clamp(0, 1)),
                tone.withValues(alpha: 0),
              ],
              const [0, 0.5, 1],
            ),
        )
        ..restore();
    }
  }

  void _flock(Canvas canvas, Size size) {
    final u = scene.part(4.4, 12.5);
    if (u <= 0 || u >= 1) return;
    final unit = size.shortestSide;
    final lead = Offset(
      (-0.25 + 1.6 * u) * size.width,
      size.height * (0.36 - 0.17 * u) +
          unit * 0.02 * math.sin(scene.time * 0.8),
    );
    final wing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = unit * 0.0052
      ..color = Color.lerp(config.landColor, config.dawn[1], 0.22)!;
    for (var i = 0; i < 11; i++) {
      // A loose V: each bird rides the air of the one before.
      final rank = (i + 1) ~/ 2, side = i.isEven ? 1.0 : -1.0;
      final sway = math.sin(scene.time * 0.9 + i * 1.7) * unit * 0.008;
      final at =
          lead +
          Offset(-rank * unit * 0.05 + sway, rank * unit * 0.021 * side + sway);
      final beat = math.sin(scene.time * 7.4 - rank * 0.7 + i * 0.3);
      final w = unit * 0.022 * (1 - 0.02 * i);
      final lift = beat * w * 0.62;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - w, at.dy - lift)
          ..quadraticBezierTo(
            at.dx - w * 0.45,
            at.dy - w * 0.34 - lift * 0.4,
            at.dx,
            at.dy,
          ) //
          ..quadraticBezierTo(
            at.dx + w * 0.45,
            at.dy - w * 0.34 - lift * 0.4,
            at.dx + w,
            at.dy - lift,
          ), //
        wing,
      );
    }
  }

  @override
  bool shouldRepaint(_ValleyPainter old) => old.config != config;
}
