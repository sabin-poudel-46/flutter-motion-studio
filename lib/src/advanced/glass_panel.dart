import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Frosted panel with a rim light that follows the finger.
class GlassPanel extends StatefulWidget {
  /// Creates a glass panel.
  const GlassPanel({
    super.key,
    required this.child,
    this.blur = 18,
    this.pressedBlur = 7,
    this.tint = const Color(0x2EFFFFFF),
    this.radius = 28,
    this.padding = const EdgeInsets.all(20),
    this.rimWidth = 1.4,
    this.lightColor = Colors.white,
    this.onTap,
  });

  /// Panel content.
  final Widget child;

  /// Blur strength at rest.
  final double blur;

  /// Blur strength while touched. Lower than [blur] makes the glass clear.
  final double pressedBlur;

  /// Colour laid over the blurred background.
  final Color tint;

  /// Corner radius.
  final double radius;

  /// Padding around the content.
  final EdgeInsets padding;

  /// Thickness of the rim light.
  final double rimWidth;

  /// Colour of the rim and of the glow under the finger.
  final Color lightColor;

  /// Called on tap.
  final VoidCallback? onTap;

  @override
  State<GlassPanel> createState() => _GlassPanelState();
}

class _GlassPanelState extends State<GlassPanel> {
  static const _home = Alignment(-0.7, -1);

  Alignment _light = _home;
  bool _touched = false;

  void _track(Offset local) {
    if (!mounted) return;
    final size = context.size;
    if (size == null || size.isEmpty) return;
    setState(() {
      _touched = true;
      _light = Alignment(
        (local.dx / size.width * 2 - 1).clamp(-1.2, 1.2),
        (local.dy / size.height * 2 - 1).clamp(-1.2, 1.2),
      );
    });
  }

  void _rest() {
    if (!mounted) return;
    setState(() {
      _touched = false;
      _light = _home;
    });
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    return MouseRegion(
      onHover: (e) => _track(e.localPosition),
      onExit: (_) => _rest(),
      child: Listener(
        onPointerDown: (e) => _track(e.localPosition),
        onPointerMove: (e) => _track(e.localPosition),
        onPointerUp: (_) => _rest(),
        onPointerCancel: (_) => _rest(),
        child: GestureDetector(
          onTap: widget.onTap,
          child: SpringBuilder(
            value: _touched ? 1 : 0,
            spring: MotionSprings.bouncy,
            child: Padding(padding: widget.padding, child: widget.child),
            builder: (context, touch, content) => SpringOffsetBuilder(
              value: Offset(_light.x, _light.y),
              spring: MotionSprings.smooth,
              child: content,
              builder: (context, light, content) {
                final t = touch.clamp(0.0, 1.0);
                final sigma =
                    widget.blur + (widget.pressedBlur - widget.blur) * t;
                final scale = Motion.reduced(context) ? 1.0 : 1 + 0.025 * touch;
                return Transform.scale(
                  scale: scale,
                  child: ClipRRect(
                    borderRadius: radius,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                      child: CustomPaint(
                        foregroundPainter: _RimPainter(
                          light: Alignment(light.dx, light.dy),
                          radius: widget.radius,
                          width: widget.rimWidth,
                          color: widget.lightColor,
                          strength: 0.75 + 0.25 * t,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.tint,
                            gradient: RadialGradient(
                              center: Alignment(light.dx, light.dy),
                              radius: 1.1,
                              colors: [
                                widget.lightColor.withValues(
                                  alpha: 0.14 + 0.2 * t,
                                ),
                                widget.lightColor.withValues(alpha: 0.06),
                              ],
                            ),
                          ),
                          child: content,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  _RimPainter({
    required this.light,
    required this.radius,
    required this.width,
    required this.color,
    required this.strength,
  });

  final Alignment light;
  final double radius;
  final double width;
  final Color color;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(width / 2), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = RadialGradient(
          center: light,
          radius: 1.3,
          colors: [
            color.withValues(alpha: strength),
            color.withValues(alpha: 0.12),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.light != light || old.strength != strength || old.color != color;
}
