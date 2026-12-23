import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../core/shading.dart';

/// Breaks its child up for a moment, like a signal that slips.
///
/// Change [trigger] to set it off. Bands tear sideways, colours separate and
/// blocks land in the wrong place, then everything locks back. It moves the
/// picture about instead of flashing it.
class GlitchBurst extends StatefulWidget {
  /// Creates a picture that can glitch.
  const GlitchBurst({
    super.key,
    required this.child,
    required this.trigger,
    this.intensity = 1,
    this.split = 10,
    this.bands = 14,
    this.duration = const Duration(milliseconds: 900),
    this.onSettled,
  });

  /// The picture. Expected to be opaque.
  final Widget child;

  /// A new value sets off a burst.
  final Object trigger;

  /// Overall strength.
  final double intensity;

  /// How far red and blue separate, in logical pixels.
  final double split;

  /// Number of bands that can tear.
  final int bands;

  /// Length of a burst.
  final Duration duration;

  /// Called when the picture is whole again.
  final VoidCallback? onSettled;

  @override
  State<GlitchBurst> createState() => _GlitchBurstState();
}

class _GlitchBurstState extends State<GlitchBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst;
  int _seed = 0;

  @override
  void initState() {
    super.initState();
    _burst =
        AnimationController(vsync: this, duration: widget.duration, value: 1)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              Motion.report(widget.onSettled);
            }
          });
  }

  @override
  void didUpdateWidget(GlitchBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    _burst.duration = widget.duration;
    if (oldWidget.trigger == widget.trigger) return;
    _seed++;
    Motion.play(context, _burst);
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CapturedChild(
    painter: _GlitchPainter(_burst, widget, _seed),
    child: widget.child,
  );
}

class _GlitchPainter extends CapturePainter {
  _GlitchPainter(this.burst, this.config, this.seed) : super(repaint: burst);
  final Animation<double> burst;
  final GlitchBurst config;
  final int seed;

  @override
  bool get active => burst.value < 1;

  static const _channels = [
    Color(0xFFFF0000),
    Color(0xFF00FF00),
    Color(0xFF0000FF),
  ];

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final t = burst.value;
    // Two shocks: a hard one at once and an aftershock.
    double shock(double at, double width) =>
        math.exp(-math.pow((t - at) / width, 2).toDouble());
    final force =
        math.min(1.0, shock(0.14, 0.13) + 0.6 * shock(0.62, 0.09)) *
        config.intensity;
    // Torn bits hold for a few frames, as a bad signal does.
    final beat = (t * config.duration.inMilliseconds / 70).floor();
    final random = math.Random(seed * 1009 + beat * 31);
    final box = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(box)
      ..drawRect(box, Paint()..color = const Color(0xFF000000));

    final n = math.max(2, config.bands);
    final cuts = [
      0.0,
      for (var i = 1; i < n; i++) (i + (random.nextDouble() - 0.5) * 0.9) / n,
      1.0,
    ];
    final tears = <double>[], splits = <double>[];
    for (var i = 0; i < n; i++) {
      final roll = random.nextDouble();
      final way = random.nextDouble() * 2 - 1;
      // Most bands barely move, a few tear a long way.
      tears.add(force * (roll > 0.62 ? way * size.width * 0.2 : way * 5));
      splits.add(
        config.split * force * (0.5 + random.nextDouble()) +
            config.split * 0.25 * math.sin(t * math.pi) * config.intensity,
      );
    }
    // Each channel is a layer of its own, tinted and then added to the others.
    // A colour filter on an image that is itself added does not add in Impeller.
    for (final (layer, tint) in _channels.indexed) {
      canvas.saveLayer(box, Paint()..blendMode = BlendMode.plus);
      for (var i = 0; i < n; i++) {
        final y0 = cuts[i] * size.height, y1 = cuts[i + 1] * size.height;
        final dx = tears[i] + (layer - 1) * splits[i];
        // Wraps round, so that a torn band never leaves a gap.
        for (final wrap in [0.0, -dx.sign * size.width]) {
          if (dx == 0 && wrap != 0) continue;
          canvas.drawImageRect(
            image,
            Rect.fromLTRB(
              0,
              y0 * pixelRatio,
              size.width * pixelRatio,
              y1 * pixelRatio,
            ),
            Rect.fromLTRB(dx + wrap, y0, dx + wrap + size.width, y1),
            Paint(),
          );
        }
      }
      canvas
        ..drawRect(
          box,
          Paint()
            ..color = tint
            ..blendMode = BlendMode.modulate,
        )
        ..restore();
    }
    // Blocks of the picture that land somewhere else.
    final blocks = (9 * force).round();
    for (var i = 0; i < blocks; i++) {
      final cell = size.shortestSide / 14;
      final w = cell * (1 + random.nextInt(5)),
          h = cell * (0.5 + random.nextInt(2));
      final x = (random.nextDouble() * (size.width - w) / cell).floor() * cell;
      final y = (random.nextDouble() * (size.height - h) / cell).floor() * cell;
      final sx = random.nextDouble() * (size.width - w);
      final sy = random.nextDouble() * (size.height - h);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(
          sx * pixelRatio,
          sy * pixelRatio,
          w * pixelRatio,
          h * pixelRatio,
        ),
        Rect.fromLTWH(x, y, w, h),
        Paint(),
      );
    }
    canvas.restore();
  }
}
