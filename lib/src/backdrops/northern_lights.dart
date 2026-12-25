import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Curtains of northern light over a starry sky, mirrored in still water.
///
/// Slow enough to sit behind a sign-in form. Put land on the [horizon] through
/// [child].
class NorthernLights extends StatefulWidget {
  /// Creates a sky that fills its box.
  const NorthernLights({
    super.key,
    this.intensity = 1,
    this.activity = 1,
    this.horizon = 0.74,
    this.lowColor = const Color(0xFF4BE3A0),
    this.highColor = const Color(0xFF7A5BD6),
    this.skyColors = const [Color(0xFF060B1F), Color(0xFF123447)],
    this.child,
  });

  /// Brightness of the lights, from 0 to about 1.5.
  final double intensity;

  /// How restless they are. Zero holds them still.
  final double activity;

  /// Where water begins, as a fraction of the height. 1 is all sky.
  final double horizon;

  /// Colour along the hem of a curtain.
  final Color lowColor;

  /// Colour towards its top.
  final Color highColor;

  /// Night sky from the top to the horizon. Two colours.
  final List<Color> skyColors;

  /// Content over the sky.
  final Widget? child;

  @override
  State<NorthernLights> createState() => _NorthernLightsState();
}

class _NorthernLightsState extends State<NorthernLights>
    with MotionTickers, SceneClock {
  @override
  bool get awake => widget.activity > 0;

  // Counted separately, so that changing the pace never makes the sky jump.
  double _sky = 40;

  @override
  void advance(double dt) => _sky += dt * widget.activity;

  @override
  void didUpdateWidget(NorthernLights oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ShaderCanvas(
        name: 'northern_lights',
        repaint: frame,
        uniforms: (u, size) => u
          ..number(_sky)
          ..number(widget.intensity)
          ..number(widget.horizon.clamp(0.05, 1.0))
          ..number(1)
          ..color(widget.skyColors.first)
          ..color(widget.skyColors.last)
          ..color(widget.lowColor)
          ..color(widget.highColor),
        fallback: _paintGlow,
      ),
      ?widget.child,
    ],
  );

  /// A plain sky with a band of light, for devices without shaders.
  void _paintGlow(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final h = widget.horizon.clamp(0.05, 1.0);
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, h, 1],
          colors: [
            widget.skyColors.first,
            widget.skyColors.last,
            widget.skyColors.first,
          ],
        ).createShader(box),
    );
    final band = Rect.fromLTRB(
      0,
      size.height * h * 0.12,
      size.width,
      size.height * h * 0.66,
    );
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.7, 0.96, 1],
          colors: [
            widget.highColor.withValues(alpha: 0),
            widget.highColor.withValues(
              alpha: 0.3 * widget.intensity.clamp(0, 1),
            ),
            widget.lowColor.withValues(
              alpha: 0.5 * widget.intensity.clamp(0, 1),
            ),
            widget.lowColor.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }
}
