import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../core/noise.dart';
import '../core/shading.dart';

/// Blows its child away as dust, and gathers it up again.
///
/// The dust is the child itself, cut into grains that keep their colours. The
/// space it took stays reserved.
class Disintegrate extends StatefulWidget {
  /// Creates a widget that can turn [child] to dust.
  const Disintegrate({
    super.key,
    required this.gone,
    required this.child,
    this.grain = 3,
    this.direction = const Offset(1, -0.55),
    this.distance = 130,
    this.turbulence = 1,
    this.duration = const Duration(milliseconds: 1700),
    this.onGone,
    this.onReturned,
  });

  /// Whether the child is dust.
  final bool gone;

  /// What to blow away.
  final Widget child;

  /// Side of a grain in logical pixels. Smaller looks finer and costs more.
  final double grain;

  /// Where the wind blows. The side it comes from crumbles last.
  final Offset direction;

  /// How far grains travel.
  final double distance;

  /// How much they scatter on the way.
  final double turbulence;

  /// Time from whole to gone.
  final Duration duration;

  /// Called when the last grain has faded.
  final VoidCallback? onGone;

  /// Called when the child is whole again.
  final VoidCallback? onReturned;

  @override
  State<Disintegrate> createState() => _DisintegrateState();
}

class _DisintegrateState extends State<Disintegrate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wind;

  @override
  void initState() {
    super.initState();
    _wind =
        AnimationController(
          vsync: this,
          duration: widget.duration,
          value: widget.gone ? 1 : 0,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            Motion.report(widget.onGone);
          } else if (status == AnimationStatus.dismissed) {
            Motion.report(widget.onReturned);
          }
        });
  }

  @override
  void didUpdateWidget(Disintegrate oldWidget) {
    super.didUpdateWidget(oldWidget);
    _wind.duration = widget.duration;
    if (oldWidget.gone != widget.gone) {
      Motion.drive(context, _wind, widget.gone ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: widget.gone,
    child: IgnorePointer(
      ignoring: widget.gone,
      child: CapturedChild(
        painter: _DustPainter(widget, _wind),
        child: widget.child,
      ),
    ),
  );
}

class _DustPainter extends CapturePainter {
  _DustPainter(this.config, this.wind) : super(repaint: wind);

  final Disintegrate config;
  final AnimationController wind;
  static final SmoothNoise _noise = SmoothNoise(12);

  @override
  bool get active => wind.value > 0;

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final t = wind.value;
    if (t >= 1) return;
    // Never more grains than a frame can move.
    final g = math.max(
      math.max(1.5, config.grain),
      math.sqrt(size.width * size.height / 9000),
    );
    final columns = (size.width / g).ceil(), rows = (size.height / g).ceil();
    final n = columns * rows;
    final transforms = Float32List(n * 4);
    final rects = Float32List(n * 4);
    final colors = Int32List(n);
    final length = config.direction.distance;
    final way = length == 0 ? const Offset(1, 0) : config.direction / length;
    // How far along the wind each corner lies, for the sweep.
    final span = size.width * way.dx.abs() + size.height * way.dy.abs();
    final origin = Offset(
      way.dx >= 0 ? size.width : 0,
      way.dy >= 0 ? size.height : 0,
    );
    final step = g * pixelRatio;
    for (var i = 0; i < n; i++) {
      final cx = i % columns * g, cy = i ~/ columns * g;
      final along =
          ((origin.dx - cx) * way.dx + (origin.dy - cy) * way.dy) / span;
      final ragged = _noise.at(cx * 0.028, cy * 0.028, 3);
      // A repeatable random number per grain, without a pattern across rows.
      final hash = ((i * 1103515245 + 12345) ^ (i << 7)) & 0x7FFFFFFF;
      final own = (hash >> 8) % 1009 / 1009;
      final start = (along * 0.52 + ragged * 0.12 + own * 0.13).clamp(
        0.0,
        0.55,
      );
      final k = ((t - start) / 0.45).clamp(0.0, 1.0);
      final go = k * k * (1.6 - 0.6 * k);
      final swirl =
          _noise.at(cx * 0.014 + k * 0.9, cy * 0.014, t * 1.4 + own * 0.35) * 5;
      final far = config.distance * go * (0.55 + 0.9 * own);
      final stray = config.distance * 0.42 * config.turbulence * go;
      final loose = g * 7 * go, spin = own * 40;
      final x =
          cx + way.dx * far + math.cos(swirl) * stray + math.cos(spin) * loose;
      final y =
          cy + way.dy * far + math.sin(swirl) * stray + math.sin(spin) * loose;
      final scale = (1 - 0.55 * k) / pixelRatio;
      final o = i * 4;
      transforms[o] = scale;
      transforms[o + 1] = 0;
      transforms[o + 2] = x;
      transforms[o + 3] = y;
      rects[o] = cx * pixelRatio;
      rects[o + 1] = cy * pixelRatio;
      rects[o + 2] = math.min(image.width + 0.0, cx * pixelRatio + step);
      rects[o + 3] = math.min(image.height + 0.0, cy * pixelRatio + step);
      final fade = k < 0.35 ? 1.0 : 1 - (k - 0.35) / 0.65;
      colors[i] = ((fade * 255).round() << 24) | 0xFFFFFF;
    }
    canvas.drawRawAtlas(
      image,
      transforms,
      rects,
      colors,
      BlendMode.modulate,
      null,
      Paint()..isAntiAlias = false,
    );
  }
}
