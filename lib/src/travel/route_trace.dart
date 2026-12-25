import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A route drawn over a map, with a marker that steers along it.
///
/// Feed [progress] from your location updates; the marker glides between them
/// and always points the way it is going.
class RouteTrace extends StatelessWidget {
  /// Creates a route.
  const RouteTrace({
    super.key,
    required this.points,
    required this.progress,
    this.child,
    this.marker,
    this.markerSize = 34,
    this.color,
    this.casingColor = Colors.white,
    this.strokeWidth = 7,
    this.smoothness = 1,
    this.duration = const Duration(milliseconds: 2600),
    this.curve = Curves.easeInOutCubic,
    this.semanticLabel = 'Route',
  });

  /// Waypoints as fractions of the box, from (0, 0) to (1, 1).
  final List<Offset> points;

  /// Distance covered, from 0 to 1.
  final double progress;

  /// The map underneath.
  final Widget? child;

  /// Marker artwork, drawn pointing right. Defaults to an arrow puck.
  final Widget? marker;

  /// Marker box.
  final double markerSize;

  /// Colour of the covered part. Defaults to primary.
  final Color? color;

  /// Outline that lifts the route off the map.
  final Color casingColor;

  /// Line thickness.
  final double strokeWidth;

  /// Corner rounding, from 0 (straight legs) to 1 (flowing curve).
  final double smoothness;

  /// Time to reach a new [progress].
  final Duration duration;

  /// Easing toward a new [progress].
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  Path _path(Size size) {
    final p = [
      for (final o in points) Offset(o.dx * size.width, o.dy * size.height),
    ];
    final path = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < p.length - 1; i++) {
      // Catmull-Rom tangents pass through every waypoint.
      final before = p[math.max(0, i - 1)];
      final after = p[math.min(p.length - 1, i + 2)];
      final a = p[i] + (p[i + 1] - before) / 6 * smoothness;
      final b = p[i + 1] - (after - p[i]) / 6 * smoothness;
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, p[i + 1].dx, p[i + 1].dy);
    }
    return path;
  }

  @override
  Widget build(BuildContext context) {
    assert(points.length > 1, 'A route needs at least two points');
    final color = this.color ?? Theme.of(context).colorScheme.primary;
    final target = progress.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel,
      value: '${(target * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final metric = _path(size).computeMetrics().first;
          return Stack(
            children: [
              if (child != null)
                Positioned.fill(child: RepaintBoundary(child: child)),
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: target),
                  duration: Motion.duration(context, duration),
                  curve: curve,
                  child: SizedBox.square(
                    dimension: markerSize,
                    child: marker ?? _Puck(color),
                  ),
                  builder: (context, t, marker) {
                    final at = metric.length * t;
                    final here = metric.getTangentForOffset(at)!;
                    // Averaging a short window keeps the nose from twitching.
                    final ahead = metric.getTangentForOffset(
                      math.min(metric.length, at + 10),
                    )!;
                    final behind = metric.getTangentForOffset(
                      math.max(0, at - 10),
                    )!;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RoutePainter(
                              metric.extractPath(0, metric.length),
                              metric.extractPath(0, at),
                              here.position,
                              points.last,
                              color,
                              casingColor,
                              strokeWidth,
                              t,
                            ),
                          ),
                        ),
                        Positioned(
                          left: here.position.dx - markerSize / 2,
                          top: here.position.dy - markerSize / 2,
                          child: Transform.rotate(
                            angle: (ahead.position - behind.position).direction,
                            child: marker,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Puck extends StatelessWidget {
  const _Puck(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: CustomPaint(painter: _ArrowPainter(color)),
  );
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    canvas.drawPath(
      Path()
        ..moveTo(u * 0.8, u * 0.5)
        ..lineTo(u * 0.3, u * 0.25)
        ..lineTo(u * 0.41, u * 0.5)
        ..lineTo(u * 0.3, u * 0.75)
        ..close(),
      Paint()
        ..color = color
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(
    this.all,
    this.done,
    this.here,
    this.end,
    this.color,
    this.casing,
    this.stroke,
    this.t,
  );

  final Path all;
  final Path done;
  final Offset here;
  final Offset end;
  final Color color;
  final Color casing;
  final double stroke;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    canvas
      ..drawPath(all, line(casing, stroke + 5))
      ..drawPath(all, line(Color.lerp(color, casing, 0.68)!, stroke))
      ..drawPath(done, line(color, stroke));
    final flag = Offset(end.dx * size.width, end.dy * size.height);
    final near = Curves.easeOut.transform(((t - 0.85) / 0.15).clamp(0, 1));
    canvas
      ..drawCircle(flag, stroke * 1.5 + 4, Paint()..color = casing)
      ..drawCircle(flag, stroke * 1.5, Paint()..color = color)
      ..drawCircle(
        flag,
        stroke * (0.8 * (1 - near) + 0.001),
        Paint()..color = casing,
      );
  }

  @override
  bool shouldRepaint(_RoutePainter old) => true;
}
