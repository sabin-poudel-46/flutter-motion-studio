import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Outlines available to [ShapeMorph].
enum MorphShape {
  /// Circle.
  circle,

  /// Rounded square.
  squircle,

  /// Eight-petal flower.
  flower,

  /// Rounded five-point star.
  star,

  /// Rounded triangle.
  triangle,

  /// Gentle four-lobe clover.
  clover,

  /// Rounded hexagon.
  hexagon,

  /// Twelve-point sunburst.
  burst;

  /// Distance from the centre at [angle], where 1 touches the bounds.
  double radiusAt(double angle) {
    double polygon(int n, double softness) {
      final step = math.pi * 2 / n;
      final a = (angle + math.pi / 2) % step - step / 2;
      final edge = math.cos(math.pi / n) / math.cos(a);
      // Blending with a circle rounds the corners.
      return edge * (1 - softness) + softness * 0.82;
    }

    final up = angle + math.pi / 2;
    return switch (this) {
      circle => 0.86,
      squircle =>
        0.8 /
            math.pow(
              math.pow(math.cos(angle).abs(), 4.5) +
                  math.pow(math.sin(angle).abs(), 4.5),
              1 / 4.5,
            ),
      flower => 0.84 + 0.12 * math.cos(up * 8),
      star => 0.72 + 0.22 * math.cos(up * 5) + 0.03 * math.cos(up * 10),
      triangle => polygon(3, 0.34) * 1.06,
      clover => 0.8 + 0.17 * math.cos(up * 4 + math.pi),
      hexagon => polygon(6, 0.2),
      burst => 0.86 + 0.07 * math.cos(up * 12),
    };
  }
}

/// A filled shape that melts from one outline into another.
///
/// Every outline is sampled at the same angles, so any pair can be blended and
/// an interrupted morph carries on from the shape on screen.
class ShapeMorph extends StatelessWidget {
  /// Creates a morphing shape.
  const ShapeMorph({
    super.key,
    required this.shape,
    this.size = 200,
    this.colors = const [Color(0xFF3657E0)],
    this.turns = 0,
    this.duration = const Duration(milliseconds: 900),
    this.curve = const SpringCurve(damping: 0.5),
    this.child,
  });

  /// Outline to show.
  final MorphShape shape;

  /// Side of the bounding square.
  final double size;

  /// Fill. More than one colour makes a diagonal gradient.
  final List<Color> colors;

  /// Rotation in turns. Change it with [shape] to spin into the new outline.
  final double turns;

  /// Length of the morph.
  final Duration duration;

  /// Easing of the morph.
  final Curve curve;

  /// Content centred on the shape and clipped to it.
  final Widget? child;

  static const _samples = 180;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<_Outline>(
    tween: _OutlineTween(
      end: _Outline(
        [
          for (var i = 0; i < _samples; i++)
            shape.radiusAt(i / _samples * math.pi * 2 - math.pi / 2),
        ],
        colors.length == 1 ? [colors.first, colors.first] : colors,
        turns,
      ),
    ),
    duration: Motion.duration(context, duration),
    curve: curve,
    child: child,
    builder: (context, outline, child) => CustomPaint(
      painter: _ShapePainter(outline),
      child: SizedBox.square(
        dimension: size,
        child: child == null
            ? null
            : ClipPath(
                clipper: _ShapeClipper(outline),
                child: Center(child: child),
              ),
      ),
    ),
  );
}

@immutable
class _Outline {
  const _Outline(this.radii, this.colors, this.turns);

  final List<double> radii;
  final List<Color> colors;
  final double turns;

  Path path(Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final n = radii.length;
    return Path()..addPolygon([
      for (var i = 0; i < n; i++)
        c +
            Offset.fromDirection(
              i / n * math.pi * 2 - math.pi / 2 + turns * math.pi * 2,
              r * radii[i],
            ),
    ], true);
  }

  @override
  bool operator ==(Object other) =>
      other is _Outline &&
      other.turns == turns &&
      _same(other.radii, radii) &&
      _same(other.colors, colors);

  @override
  int get hashCode =>
      Object.hash(turns, Object.hashAll(radii), Object.hashAll(colors));

  static bool _same(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _OutlineTween extends Tween<_Outline> {
  _OutlineTween({super.end});

  @override
  _Outline lerp(double t) => _Outline(
    [
      for (var i = 0; i < begin!.radii.length; i++)
        begin!.radii[i] + (end!.radii[i] - begin!.radii[i]) * t,
    ],
    [
      for (var i = 0; i < end!.colors.length; i++)
        Color.lerp(
          begin!.colors[i % begin!.colors.length],
          end!.colors[i],
          t.clamp(0, 1),
        )!,
    ],
    begin!.turns + (end!.turns - begin!.turns) * t,
  );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.outline);

  final _Outline outline;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    outline.path(size),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: outline.colors,
      ).createShader(Offset.zero & size),
  );

  @override
  bool shouldRepaint(_ShapePainter old) => old.outline != outline;
}

class _ShapeClipper extends CustomClipper<Path> {
  _ShapeClipper(this.outline);

  final _Outline outline;

  @override
  Path getClip(Size size) => outline.path(size);

  @override
  bool shouldReclip(_ShapeClipper old) => old.outline != outline;
}
