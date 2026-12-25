import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';
import '../core/particles.dart';
import '../core/space.dart';

/// A journey over the surface of a [DotGlobe], in degrees.
class GlobeRoute {
  /// Creates a route between two places.
  const GlobeRoute({
    required this.fromLatitude,
    required this.fromLongitude,
    required this.toLatitude,
    required this.toLongitude,
  });

  /// Start, in degrees north.
  final double fromLatitude;

  /// Start, in degrees east.
  final double fromLongitude;

  /// Destination, in degrees north.
  final double toLatitude;

  /// Destination, in degrees east.
  final double toLongitude;
}

/// A globe made of dots that spins under a finger.
///
/// Routes rise off the surface as arcs with a pulse running along each. Flick
/// it and it keeps turning, then eases back to its own slow spin.
class DotGlobe extends StatefulWidget {
  /// Creates a globe that fits its box.
  const DotGlobe({
    super.key,
    this.routes = const [],
    this.isLand,
    this.dots = 2600,
    this.landColor = const Color(0xFF2B50E0),
    this.seaColor = const Color(0xFFB9C4E4),
    this.routeColor = const Color(0xFFE8552D),
    this.idleSpin = 0.22,
    this.tilt = 0.36,
    this.semanticLabel = 'Globe',
  });

  /// Journeys to show.
  final List<GlobeRoute> routes;

  /// Tells land from sea at a latitude and longitude in degrees. The default
  /// makes up a planet.
  final bool Function(double latitude, double longitude)? isLand;

  /// Number of dots over the whole sphere.
  final int dots;

  /// Colour of dots on land.
  final Color landColor;

  /// Colour of dots at sea.
  final Color seaColor;

  /// Colour of routes.
  final Color routeColor;

  /// Turning speed when left alone, in radians per second.
  final double idleSpin;

  /// Lean towards the viewer, in radians.
  final double tilt;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<DotGlobe> createState() => _DotGlobeState();
}

class _DotGlobeState extends State<DotGlobe> with MotionTickers, SceneClock {
  late final Spin _spin = Spin(yaw: 0.6, pitch: widget.tilt);
  late ParticlePool _dots;
  late List<bool> _land;
  late List<double> _px, _py, _pz;

  @override
  void initState() {
    super.initState();
    _build();
  }

  void _build() {
    final n = math.max(50, widget.dots);
    final noise = SmoothNoise(17);
    bool invented(double x, double y, double z) =>
        noise.at(x * 1.5 + 4, y * 1.5, z * 1.5) +
            0.4 * noise.at(x * 3.6, y * 3.6 + 8, z * 3.6) >
        0.07;
    _dots = ParticlePool(n);
    _px = List.filled(n, 0);
    _py = List.filled(n, 0);
    _pz = List.filled(n, 0);
    _land = List.filled(n, false);
    for (var i = 0; i < n; i++) {
      // A Fibonacci spiral puts every dot at the same distance from the next.
      final y = 1 - 2 * (i + 0.5) / n;
      final r = math.sqrt(1 - y * y);
      final a = i * 2.399963229728653;
      _px[i] = math.sin(a) * r;
      _py[i] = -y;
      _pz[i] = math.cos(a) * r;
      _land[i] =
          widget.isLand?.call(
            math.asin(y) * 180 / math.pi,
            math.atan2(_px[i], _pz[i]) * 180 / math.pi,
          ) ??
          invented(_px[i], _py[i], _pz[i]);
    }
  }

  @override
  void didUpdateWidget(DotGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dots != widget.dots || oldWidget.isLand != widget.isLand) {
      _build();
    }
    wake();
  }

  @override
  bool get awake =>
      widget.idleSpin != 0 ||
      widget.routes.isNotEmpty ||
      _spin.held ||
      _spin.yawRate.abs() > 0.004 ||
      (_spin.pitch - widget.tilt).abs() > 0.002;

  @override
  void advance(double dt) =>
      _spin.step(dt, idle: widget.idleSpin, level: widget.tilt);

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    image: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: (_) => _spin.held = true,
      onPanUpdate: (d) {
        _spin.drag(d.delta.dx, d.delta.dy);
        wake();
      },
      onPanEnd: (d) {
        _spin.fling(
          d.velocity.pixelsPerSecond.dx,
          d.velocity.pixelsPerSecond.dy,
        );
        wake();
      },
      onPanCancel: () => _spin.held = false,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _GlobePainter(this, widget, frame),
        ),
      ),
    ),
  );
}

class _GlobePainter extends CustomPainter {
  _GlobePainter(this.globe, this.config, Listenable frame)
    : super(repaint: frame);
  final _DotGlobeState globe;
  final DotGlobe config;
  final Camera3 _camera = Camera3();

  static List<double> _point(double latitude, double longitude) {
    final a = latitude * math.pi / 180, o = longitude * math.pi / 180;
    return [math.sin(o) * math.cos(a), -math.sin(a), math.cos(o) * math.cos(a)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide * 0.38;
    final c = size.center(Offset(0, -radius * 0.04));
    _camera
      ..distance = radius * 4.6
      ..aim(globe._spin.yaw, globe._spin.pitch);
    // A sphere seen from nearby hides a little more than half of itself.
    final rim = radius * radius / _camera.distance;
    final edge = radius / math.sqrt(1 - math.pow(radius / _camera.distance, 2));
    final dots = globe._dots;
    final base =
        radius *
        3.1 /
        math.sqrt(dots.count); // Keeps an even tone at any count.

    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, radius * 1.17),
        width: radius * 1.3,
        height: radius * 0.13,
      ),
      Paint()
        ..color = config.seaColor.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.06),
    );

    void side({required bool front}) {
      for (var i = 0; i < dots.count; i++) {
        _camera.project(
          globe._px[i] * radius,
          globe._py[i] * radius,
          globe._pz[i] * radius,
        );
        final facing = (_camera.z - rim) / (radius - rim);
        if ((facing > 0) != front) {
          dots.alpha[i] = 0;
          continue;
        }
        final land = globe._land[i];
        dots
          ..x[i] = c.dx + _camera.sx
          ..y[i] = c.dy + _camera.sy
          ..color[i] = (land ? config.landColor : config.seaColor).toARGB32()
          ..size[i] =
              base * _camera.scale * (land ? 0.8 : 0.5) * (front ? 1 : 0.8)
          ..alpha[i] = front
              ? (0.35 + 0.65 * math.min(1, facing * 2.4)) * (land ? 1 : 0.9)
              : (land ? 0.16 : 0.07);
      }
      dots.draw(canvas);
    }

    side(front: false);
    // Air: the surface is a shade denser towards the rim.
    canvas.drawCircle(
      c,
      edge,
      Paint()
        ..shader = RadialGradient(
          colors: [
            config.landColor.withValues(alpha: 0),
            config.landColor.withValues(alpha: 0.015),
            config.landColor.withValues(alpha: 0.11),
          ],
          stops: const [0, 0.72, 1],
        ).createShader(Rect.fromCircle(center: c, radius: edge)),
    );
    side(front: true);
    for (final (i, route) in config.routes.indexed) {
      _route(canvas, c, radius, rim, route, i);
    }
  }

  void _route(
    Canvas canvas,
    Offset c,
    double radius,
    double rim,
    GlobeRoute route,
    int index,
  ) {
    final a = _point(route.fromLatitude, route.fromLongitude);
    final b = _point(route.toLatitude, route.toLongitude);
    final cosine = (a[0] * b[0] + a[1] * b[1] + a[2] * b[2]).clamp(-1.0, 1.0);
    final angle = math.acos(cosine);
    if (angle < 0.01) return;
    final sine = math.sin(angle);
    const steps = 44;
    final points = List<Offset>.filled(steps + 1, Offset.zero);
    final seen = List<double>.filled(steps + 1, 0);
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      // The straightest way over a sphere, lifted off in the middle.
      final p = math.sin((1 - t) * angle) / sine;
      final q = math.sin(t * angle) / sine;
      final lift =
          radius * (1 + 0.3 * math.min(1, angle / 1.6) * math.sin(t * math.pi));
      _camera.project(
        (a[0] * p + b[0] * q) * lift,
        (a[1] * p + b[1] * q) * lift,
        (a[2] * p + b[2] * q) * lift,
      );
      points[i] = c + Offset(_camera.sx, _camera.sy);
      final outside = math.sqrt(
        _camera.sx * _camera.sx + _camera.sy * _camera.sy,
      );
      final front = ((_camera.z - rim) / (radius * 0.16)).clamp(0.0, 1.0);
      final clear = ((outside - radius) / (radius * 0.06)).clamp(0.0, 1.0);
      seen[i] = math.max(front, clear);
    }
    final head = (globe.time * 0.36 + index * 0.37) % 1.35;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < steps; i++) {
      final t = (i + 0.5) / steps;
      final behind = head - t;
      final pulse = behind < 0 ? 0.0 : math.exp(-behind * 7);
      canvas.drawLine(
        points[i],
        points[i + 1],
        line
          ..strokeWidth = radius * (0.009 + 0.015 * pulse)
          ..color = config.routeColor.withValues(
            alpha: seen[i] * (0.28 + 0.72 * pulse),
          ),
      );
    }
    for (final (end, t) in [(0, 0.0), (steps, 1.0)]) {
      final since = head - t;
      final ring = since < 0 ? 1.0 : (since / 0.34).clamp(0.0, 1.0);
      canvas
        ..drawCircle(
          points[end],
          radius * 0.022,
          Paint()..color = config.routeColor.withValues(alpha: seen[end]),
        )
        ..drawCircle(
          points[end],
          radius * (0.022 + 0.085 * ring),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = radius * 0.01
            ..color = config.routeColor.withValues(
              alpha: seen[end] * (1 - ring) * 0.9,
            ),
        );
    }
  }

  @override
  bool shouldRepaint(_GlobePainter old) => old.config != config;
}
