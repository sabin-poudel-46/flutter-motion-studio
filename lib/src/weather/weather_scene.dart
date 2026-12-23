import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Sky conditions.
enum WeatherKind {
  /// Clear sky.
  clear,

  /// Broken cloud.
  cloudy,

  /// Steady rain.
  rain,

  /// Falling snow.
  snow,

  /// Heavy rain with distant lightning.
  storm,
}

/// A living sky that moves from one condition to another without a cut.
///
/// Clouds gather, light drains and rain builds up. Nothing is swapped.
class WeatherScene extends StatefulWidget {
  /// Creates a sky.
  const WeatherScene({
    super.key,
    required this.kind,
    this.night = false,
    this.wind = 0.3,
    this.intensity = 1,
    this.lightning = true,
    this.transition = const Duration(milliseconds: 1800),
    this.child,
  });

  /// Condition to show.
  final WeatherKind kind;

  /// Whether it is night.
  final bool night;

  /// Wind from -1 (left) to 1 (right). Tilts rain and moves clouds.
  final double wind;

  /// Amount of rain or snow, from 0 to 1.
  final double intensity;

  /// Whether storms light up. The glow is soft and never strobes.
  final bool lightning;

  /// Time to move to a new condition.
  final Duration transition;

  /// Content over the sky.
  final Widget? child;

  @override
  State<WeatherScene> createState() => _WeatherSceneState();
}

class _WeatherSceneState extends State<WeatherScene>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  double _before = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (t) => _time.value = _before + t.inMicroseconds / 1e6,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _before = _time.value;
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _before = _time.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final amount = widget.intensity.clamp(0.0, 1.0);
    return Semantics(
      label: '${k.name}${widget.night ? ', night' : ''}',
      child: ValuesBuilder(
        duration: widget.transition,
        curve: Curves.easeInOutSine,
        values: [
          // cloud cover, gloom, rain, snow, storm, night, wind
          switch (k) {
            WeatherKind.clear => 0.12,
            WeatherKind.cloudy => 0.7,
            _ => 1,
          },
          switch (k) {
            WeatherKind.clear => 0,
            WeatherKind.cloudy => 0.3,
            WeatherKind.snow => 0.45,
            WeatherKind.rain => 0.7,
            WeatherKind.storm => 1,
          },
          k == WeatherKind.rain
              ? 0.65 * amount
              : (k == WeatherKind.storm ? amount : 0),
          k == WeatherKind.snow ? amount : 0,
          k == WeatherKind.storm && widget.lightning ? 1 : 0,
          widget.night ? 1 : 0,
          widget.wind.clamp(-1.0, 1.0),
        ],
        builder: (context, v) => Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: ClipRect(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SkyPainter(
                      _time,
                      cover: v[0],
                      gloom: v[1],
                      rain: v[2],
                      snow: v[3],
                      storm: v[4],
                      night: v[5],
                      wind: v[6],
                    ),
                  ),
                ),
              ),
            ),
            widget.child ?? const SizedBox.expand(),
          ],
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(
    this.time, {
    required this.cover,
    required this.gloom,
    required this.rain,
    required this.snow,
    required this.storm,
    required this.night,
    required this.wind,
  }) : super(repaint: time);

  final ValueNotifier<double> time;
  final double cover;
  final double gloom;
  final double rain;
  final double snow;
  final double storm;
  final double night;
  final double wind;

  /// A fixed random number for item [i].
  static double _rand(int i, int salt) {
    final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  static Color _mix(int a, int b, double t) =>
      Color.lerp(Color(a), Color(b), t)!;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final h = size.height;
    final all = Offset.zero & size;
    final high = Color.lerp(
      _mix(0xFF2F86D6, 0xFF4B6078, gloom),
      _mix(0xFF0B1638, 0xFF141B2A, gloom),
      night,
    )!;
    final low = Color.lerp(
      _mix(0xFFA9DCF7, 0xFF93A4B3, gloom),
      _mix(0xFF35487E, 0xFF323E52, gloom),
      night,
    )!;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [high, low],
        ).createShader(all),
    );

    final stars = night * (1 - cover);
    if (stars > 0.02) {
      for (var i = 0; i < 46; i++) {
        final glow = 0.55 + 0.45 * math.sin(t * (0.8 + _rand(i, 3)) + i * 2.4);
        canvas.drawCircle(
          Offset(_rand(i, 1) * w, _rand(i, 2) * h * 0.72),
          0.7 + 1.1 * _rand(i, 4),
          Paint()..color = Colors.white.withValues(alpha: stars * glow),
        );
      }
    }

    // The sun sinks as the moon rises, both behind the clouds.
    final clear =
        (1 - gloom * 0.85) * (1 - ((cover - 0.7) / 0.28).clamp(0.0, 1.0));
    final sun = Offset(w * 0.7, h * (0.27 + 0.75 * night));
    final moon = Offset(w * 0.7, h * (0.27 - 0.7 * (1 - night)));
    if (night < 1 && clear > 0.02) {
      for (var i = 3; i > 0; i--) {
        final swell = 1 + 0.035 * math.sin(t * 0.9 + i);
        canvas.drawCircle(
          sun,
          (34 + i * 24) * swell,
          Paint()
            ..color = const Color(
              0xFFFFE9A8,
            ).withValues(alpha: 0.13 * clear * (1 - night)),
        );
      }
      canvas.drawCircle(
        sun,
        36,
        Paint()..color = const Color(0xFFFFD257).withValues(alpha: clear),
      );
    }
    if (night > 0) {
      final face = Paint()
        ..color = const Color(0xFFF1EFDF).withValues(alpha: clear * night);
      canvas
        ..drawCircle(
          moon,
          58,
          Paint()
            ..color = const Color(
              0xFFF1EFDF,
            ).withValues(alpha: 0.09 * clear * night),
        )
        ..drawPath(
          Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: moon, radius: 32)),
            Path()..addOval(
              Rect.fromCircle(center: moon + const Offset(15, -9), radius: 27),
            ),
          ),
          face,
        );
    }

    // One slow double glow every few seconds, well under any flash limit.
    final cycle = (t + 5.4) % 6.5;
    final glow =
        storm *
        (math.exp(-math.pow((cycle - 0.25) / 0.09, 2)) * 0.6 +
            math.exp(-math.pow((cycle - 0.72) / 0.22, 2)));
    final strike = ((t + 5.4) / 6.5).floor();

    for (var layer = 0; layer < 3; layer++) {
      _clouds(canvas, size, layer, t, glow, strike);
      if (layer == 1) {
        if (rain > 0.01) _drops(canvas, size, t);
        if (snow > 0.01) _flakes(canvas, size, t);
      }
    }
    if (glow > 0.01) {
      canvas.drawRect(
        all,
        Paint()..color = const Color(0xFFD5DEFF).withValues(alpha: 0.13 * glow),
      );
    }
  }

  void _clouds(
    Canvas canvas,
    Size size,
    int layer,
    double t,
    double glow,
    int strike,
  ) {
    final w = size.width;
    final h = size.height;
    final count = 3 + layer;
    final light = Color.lerp(
      _mix(0xFFFFFFFF, 0xFF8895A4, gloom),
      _mix(0xFF5B6990, 0xFF3A4458, gloom),
      night,
    )!;
    final shade = Color.lerp(
      _mix(0xFFD6E6F3, 0xFF5E6B7B, gloom),
      _mix(0xFF3C4870, 0xFF262E3E, gloom),
      night,
    )!;
    for (var i = 0; i < count; i++) {
      final id = layer * 10 + i;
      // Each cloud has its own moment to arrive, so cover builds up gradually.
      final due = 0.05 + 0.85 * ((i * 3 + layer * 2) % 11) / 11;
      final here = Curves.easeInOut.transform(
        ((cover - due) / 0.14).clamp(0.0, 1.0),
      );
      if (here <= 0) continue;
      final scale = (0.75 + 0.5 * _rand(id, 7)) * (0.8 + layer * 0.28);
      final wide = 150 * scale;
      final drift = t * (5 + 5.0 * layer) * (0.35 + wind.abs() * 1.6);
      final span = w + wide * 2;
      var x =
          (_rand(id, 8) * 0.4 + i / count) * span + (wind < 0 ? -drift : drift);
      x = (x % span + span) % span - wide;
      final y = h * (0.05 + 0.3 * _rand(id, 9)) + layer * 14 - (1 - here) * 26;
      final lit = i == strike % count ? glow : glow * 0.35;
      final box = Rect.fromLTWH(
        x - wide * 0.55,
        y - 40 * scale,
        wide * 1.1,
        84 * scale,
      );
      final body = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - wide / 2, y, wide, 38 * scale),
            Radius.circular(19 * scale),
          ),
        );
      for (final (dx, dy, r) in const [
        (-0.22, 0.0, 26.0),
        (0.02, -11.0, 36.0),
        (0.25, 2.0, 24.0),
      ]) {
        final puff = 1 + 0.02 * math.sin(t * 0.6 + id + dx * 9);
        body.addOval(
          Rect.fromCircle(
            center: Offset(x + wide * dx, y + (6 + dy) * scale),
            radius: r * scale * puff,
          ),
        );
      }
      const glowTint = Color(0xFFDDE4FF);
      canvas.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(light, glowTint, lit * 0.7)!.withValues(alpha: here),
              Color.lerp(shade, glowTint, lit * 0.9)!.withValues(alpha: here),
            ],
            stops: const [0.25, 0.95],
          ).createShader(box),
      );
    }
  }

  void _drops(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final slope = wind * 0.32;
    for (var depth = 0; depth < 2; depth++) {
      final n = ((depth == 0 ? 90 : 60) * rain).round();
      if (n == 0) continue;
      final length = (depth == 0 ? 13.0 : 24.0) * (0.7 + 0.5 * rain);
      final points = Float32List(n * 4);
      for (var i = 0; i < n; i++) {
        final id = i + depth * 200;
        final speed = (depth == 0 ? 1.15 : 1.75) * (0.85 + 0.3 * _rand(id, 11));
        final fall = (_rand(id, 12) + t * speed) % 1.0;
        final y = h * 0.12 + fall * (h * 0.95 + length) - length;
        // Starts upwind, so slanting rain still covers both sides.
        final x =
            _rand(id, 13) * (w + h * slope.abs()) -
            (slope > 0 ? h * slope : 0) +
            y * slope;
        points
          ..[i * 4] = x
          ..[i * 4 + 1] = y
          ..[i * 4 + 2] = x + length * slope
          ..[i * 4 + 3] = y + length;
      }
      canvas.drawRawPoints(
        PointMode.lines,
        points,
        Paint()
          ..strokeWidth = depth == 0 ? 1.3 : 2.1
          ..strokeCap = StrokeCap.round
          ..color = const Color(
            0xFFDCEBFA,
          ).withValues(alpha: depth == 0 ? 0.42 : 0.66),
      );
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final hits = (16 * rain).round();
    for (var i = 0; i < hits; i++) {
      final clock = t * 1.7 + _rand(i, 21);
      final life = clock % 1.0;
      final turn = clock.floor() * 37 + i;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            _rand(turn, 22) * w,
            h * (0.94 + 0.05 * _rand(turn, 23)),
          ),
          width: 22 * life,
          height: 6 * life,
        ),
        ring
          ..color = const Color(0xFFDCEBFA).withValues(alpha: 0.6 * (1 - life)),
      );
    }
  }

  void _flakes(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    for (var depth = 0; depth < 3; depth++) {
      final n = (const [60, 38, 18][depth] * snow).round();
      if (n == 0) continue;
      final points = Float32List(n * 2);
      for (var i = 0; i < n; i++) {
        final id = i + depth * 100;
        final speed = (0.09 + depth * 0.045) * (0.8 + 0.4 * _rand(id, 31));
        final fall = (_rand(id, 32) + t * speed) % 1.0;
        final sway = math.sin(t * (0.7 + _rand(id, 33)) + id) * (7 + depth * 5);
        final x = _rand(id, 34) * w + fall * h * wind * 0.55 + sway;
        points
          ..[i * 2] = (x % w + w) % w
          ..[i * 2 + 1] = h * 0.1 + fall * h * 0.95;
      }
      canvas.drawRawPoints(
        PointMode.points,
        points,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = const [2.6, 4.4, 7.0][depth]
          ..color = Colors.white.withValues(
            alpha: const [0.65, 0.85, 0.92][depth],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => true;
}
