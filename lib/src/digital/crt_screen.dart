import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Shows its child on the curved glass of an old television.
///
/// With scan lines, coloured phosphor and stray light. Turning [on] off makes
/// the picture collapse to a line and then to a dot.
class CrtScreen extends StatefulWidget {
  /// Creates a screen.
  const CrtScreen({
    super.key,
    required this.child,
    this.on = true,
    this.curve = 1,
    this.scanLines = 0.55,
    this.linePitch = 3,
    this.fringe = 1,
    this.glow = 0.8,
    this.live = false,
  });

  /// The programme.
  final Widget child;

  /// Whether the set is switched on.
  final bool on;

  /// Bulge of the glass, from 0 to about 2.
  final double curve;

  /// Strength of scan lines and phosphor stripes, from 0 to 1.
  final double scanLines;

  /// Distance between scan lines in logical pixels.
  final double linePitch;

  /// How far red and blue stray in the corners.
  final double fringe;

  /// How much bright parts bleed.
  final double glow;

  /// Set to true when [child] moves. A still child is captured once.
  final bool live;

  @override
  State<CrtScreen> createState() => _CrtScreenState();
}

class _CrtScreenState extends State<CrtScreen> with MotionTickers, SceneClock {
  late double _power = widget.on ? 1 : 0;

  @override
  bool get awake => widget.on || _power > 0;

  @override
  void didUpdateWidget(CrtScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) =>
      _power = (_power + (widget.on ? dt / 0.75 : -dt / 0.6)).clamp(0.0, 1.0);

  @override
  void settle() => _power = widget.on ? 1 : 0;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.on,
    child: ExcludeSemantics(
      excluding: !widget.on,
      child: ShaderEffect(
        name: 'crt_screen',
        repaint: frame,
        live: widget.live,
        uniforms: (u, size) => u
          ..number(time)
          ..number(_power)
          ..number(widget.curve)
          ..number(widget.scanLines)
          ..number(math.max(1.5, widget.linePitch))
          ..number(widget.fringe)
          ..number(widget.glow),
        fallback: _paintFlat,
        child: widget.child,
      ),
    ),
  );

  /// A flat screen with scan lines, for devices without shaders.
  void _paintFlat(Canvas canvas, Size size, ui.Image image) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = const Color(0xFF0B0B0E));
    if (_power <= 0) return;
    final tall = ((_power - 0.32) / 0.68).clamp(0.006, 1.0);
    final wide = (_power / 0.38).clamp(0.01, 1.0);
    final picture = Rect.fromCenter(
      center: box.center,
      width: size.width * wide,
      height: size.height * tall,
    );
    paintWhole(canvas, image, picture);
    canvas.drawRect(
      picture,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, math.max(1.5, widget.linePitch)),
          [
            const Color(0x00000000),
            Color.fromRGBO(0, 0, 0, 0.5 * widget.scanLines.clamp(0, 1)),
          ],
          null,
          TileMode.mirror,
        ),
    );
  }
}
