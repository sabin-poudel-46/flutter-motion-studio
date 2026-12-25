import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Glyphs drawn by [LineMorphIcon]. Each is exactly three strokes.
enum LineGlyph {
  /// Three bars.
  menu(0, [(-.36, -.24, .36, -.24), (-.36, 0, .36, 0), (-.36, .24, .36, .24)]),

  /// A cross.
  close(1, [(-.26, -.26, .26, .26), (0, 0, 0, 0), (-.26, .26, .26, -.26)]),

  /// Arrow pointing left.
  back(2, [(-.34, 0, -.08, -.26), (-.34, 0, .36, 0), (-.34, 0, -.08, .26)]),

  /// A tick.
  check(1, [(-.32, .03, -.1, .25), (-.1, .25, -.1, .25), (-.1, .25, .34, -.2)]),

  /// A plus.
  plus(1, [(0, -.34, 0, .34), (0, 0, 0, 0), (-.34, 0, .34, 0)]),

  /// A minus.
  minus(0, [(-.34, 0, .34, 0), (-.34, 0, .34, 0), (-.34, 0, .34, 0)]),

  /// Chevron pointing down.
  expand(0, [(-.28, -.13, 0, .15), (0, .15, 0, .15), (0, .15, .28, -.13)]),

  /// Sorting bars of decreasing length.
  filter(0, [
    (-.36, -.24, .36, -.24),
    (-.22, 0, .22, 0),
    (-.08, .24, .08, .24),
  ]);

  const LineGlyph(this.halfTurns, this.strokes);

  /// Extra half-turns this glyph sits at, so changes also rotate.
  final int halfTurns;

  /// Stroke endpoints in units of the icon size, centred on zero.
  final List<(num, num, num, num)> strokes;
}

/// An icon that morphs between glyphs by moving three strokes.
///
/// Any glyph can become any other, and a change mid-morph continues from the
/// strokes' current positions.
class LineMorphIcon extends StatelessWidget {
  /// Creates a morphing icon.
  const LineMorphIcon({
    super.key,
    required this.glyph,
    this.size = 28,
    this.color,
    this.strokeWidth,
    this.duration = const Duration(milliseconds: 460),
    this.curve = const SpringCurve(damping: 0.72),
    this.semanticLabel,
  });

  /// Glyph to show.
  final LineGlyph glyph;

  /// Icon size.
  final double size;

  /// Stroke colour. Defaults to the ambient icon colour.
  final Color? color;

  /// Stroke width. Defaults to a tenth of [size].
  final double? strokeWidth;

  /// Length of the morph.
  final Duration duration;

  /// Easing of the morph.
  final Curve curve;

  /// Accessibility label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: semanticLabel,
      child: TweenAnimationBuilder<_Strokes>(
        tween: _StrokesTween(end: _Strokes.of(glyph)),
        duration: Motion.duration(context, duration),
        curve: curve,
        builder: (context, strokes, _) => CustomPaint(
          size: Size.square(size),
          painter: _StrokePainter(strokes, color, strokeWidth ?? size * 0.1),
        ),
      ),
    );
  }
}

@immutable
class _Strokes {
  const _Strokes(this.values, this.angle);

  factory _Strokes.of(LineGlyph glyph) => _Strokes([
    for (final (a, b, c, d) in glyph.strokes) ...[
      a.toDouble(),
      b.toDouble(),
      c.toDouble(),
      d.toDouble(),
    ],
  ], glyph.halfTurns * math.pi);

  final List<double> values;
  final double angle;

  // Glyph instances are rebuilt on every frame; equality keeps the implicit
  // animation from restarting when nothing changed.
  @override
  bool operator ==(Object other) {
    if (other is! _Strokes || other.angle != angle) return false;
    for (var i = 0; i < values.length; i++) {
      if (other.values[i] != values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(angle, Object.hashAll(values));
}

class _StrokesTween extends Tween<_Strokes> {
  _StrokesTween({super.end});

  @override
  _Strokes lerp(double t) => _Strokes([
    for (var i = 0; i < 12; i++)
      begin!.values[i] + (end!.values[i] - begin!.values[i]) * t,
  ], begin!.angle + (end!.angle - begin!.angle) * t);
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes, this.color, this.width);

  final _Strokes strokes;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(strokes.angle);
    final v = strokes.values;
    for (var i = 0; i < 12; i += 4) {
      final a = Offset(v[i], v[i + 1]) * u;
      final b = Offset(v[i + 2], v[i + 3]) * u;
      // Collapsed strokes hide under their neighbours instead of leaving a dot.
      if ((a - b).distance < u * 0.02) continue;
      canvas.drawLine(a, b, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.strokes != strokes || old.color != color || old.width != width;
}
