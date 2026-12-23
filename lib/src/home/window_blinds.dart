import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Venetian blinds over a view. Drag to raise them; tilt to let light in.
class WindowBlinds extends StatefulWidget {
  /// Creates blinds in front of [child].
  const WindowBlinds({
    super.key,
    required this.child,
    required this.lowered,
    required this.onLoweredChanged,
    this.tilt = 0,
    this.slats = 12,
    this.color = const Color(0xFFF4EBDD),
    this.spring,
    this.stagger = 0.35,
    this.tiltDuration = const Duration(milliseconds: 900),
    this.semanticLabel = 'Blinds',
  }) : assert(slats > 1),
       assert(stagger >= 0 && stagger < 1);

  /// The view behind.
  final Widget child;

  /// How far they are down, from 0 (up) to 1 (down).
  final double lowered;

  /// Called while dragging.
  final ValueChanged<double> onLoweredChanged;

  /// Angle of the slats, from 0 (closed) to 1 (edge on).
  final double tilt;

  /// Number of slats.
  final int slats;

  /// Slat colour.
  final Color color;

  /// Spring that carries the bottom rail.
  final SpringDescription? spring;

  /// How much the tilt travels from the top slat to the bottom one.
  final double stagger;

  /// Length of a change of tilt.
  final Duration tiltDuration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<WindowBlinds> createState() => _WindowBlindsState();
}

class _WindowBlindsState extends State<WindowBlinds> {
  double _raw = 0;

  @override
  Widget build(BuildContext context) {
    final down = widget.lowered.clamp(0.0, 1.0);
    String say(double v) => '${(v.clamp(0, 1) * 100).round()}% down';
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: say(down),
      increasedValue: say(down + 0.1),
      decreasedValue: say(down - 0.1),
      onIncrease: () => widget.onLoweredChanged(math.min(1, down + 0.1)),
      onDecrease: () => widget.onLoweredChanged(math.max(0, down - 0.1)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragStart: (_) => _raw = down,
        onVerticalDragUpdate: (d) {
          final h = context.size?.height ?? 1;
          _raw = (_raw + d.primaryDelta! / h).clamp(0.0, 1.0);
          widget.onLoweredChanged(_raw);
        },
        child: ClipRect(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              RepaintBoundary(child: ExcludeSemantics(child: widget.child)),
              Positioned.fill(
                child: SpringBuilder(
                  value: down,
                  spring: widget.spring ?? MotionSprings.smooth,
                  builder: (context, down, _) => ValuesBuilder(
                    values: List.filled(
                      widget.slats,
                      widget.tilt.clamp(0.0, 1.0),
                    ),
                    duration: widget.tiltDuration,
                    stagger: widget.stagger,
                    curve: const SpringCurve(damping: 0.65),
                    builder: (context, tilts) => CustomPaint(
                      painter: _BlindsPainter(down, tilts, widget.color),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlindsPainter extends CustomPainter {
  _BlindsPainter(this.down, this.tilts, this.color);
  final double down;
  final List<double> tilts;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final n = tilts.length;
    const box = 16.0;
    const rail = 12.0;
    const stacked = 4.5;
    final w = size.width;
    final pitch = (size.height - box - rail) / n;
    final bottom =
        box + stacked * n + (size.height - box - rail - stacked * n) * down;
    final dim = 1 - tilts.reduce((a, b) => a + b) / n;

    // Closed blinds keep light out of the room; tilted ones let it through.
    canvas.drawRect(
      Rect.fromLTRB(0, box, w, math.max(box, bottom)),
      Paint()
        ..color = const Color(
          0xFF1C1A26,
        ).withValues(alpha: (0.4 * dim).clamp(0.0, 1.0)),
    );

    final cord = Paint()
      ..strokeWidth = 2
      ..color = Color.lerp(color, Colors.black, 0.35)!;
    for (final x in [0.2, 0.8]) {
      canvas.drawLine(Offset(w * x, box), Offset(w * x, bottom), cord);
    }
    for (var i = 0; i < n; i++) {
      // Slats hang on the cords until the rail comes up and collects them,
      // lowest first.
      final hang = box + pitch * (i + 0.5);
      final rest = bottom - stacked * (n - i - 0.5);
      final y = math.min(hang, rest);
      final gathered = ((hang - rest) / pitch).clamp(0.0, 1.0);
      final tilt = tilts[i].clamp(0.0, 1.1);
      final open = math.cos(tilt * math.pi / 2 * 0.94).abs();
      final h =
          math.max(3.0, pitch * 1.06 * open) * (1 - gathered) +
          (stacked - 0.8) * gathered;
      final slat = Rect.fromCenter(
        center: Offset(w / 2, y),
        width: w - 6,
        height: h,
      );
      final lit = Color.lerp(color, Colors.white, 0.3 * tilt.clamp(0, 1))!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(slat, Radius.circular(math.min(3, h / 2))),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [lit, Color.lerp(color, Colors.black, 0.17)!],
          ).createShader(slat),
      );
    }
    final edge = Color.lerp(color, Colors.black, 0.1)!;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, bottom, w, rail),
          const Radius.circular(4),
        ),
        Paint()..color = edge,
      )
      ..drawRect(Rect.fromLTWH(0, 0, w, box), Paint()..color = edge)
      ..drawRect(
        Rect.fromLTWH(0, box - 2, w, 2),
        Paint()..color = Color.lerp(color, Colors.black, 0.28)!,
      );
  }

  @override
  bool shouldRepaint(_BlindsPainter old) => true;
}
