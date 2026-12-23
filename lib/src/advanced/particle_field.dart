import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Drifting particles that link to their neighbours and scatter from a touch.
class ParticleField extends StatefulWidget {
  /// Creates a particle field behind [child].
  const ParticleField({
    super.key,
    this.count = 46,
    this.color = const Color(0xFFBBD3FF),
    this.linkColor,
    this.linkDistance = 78,
    this.speed = 16,
    this.repelRadius = 96,
    this.repelForce = 900,
    this.particleSize = 2.4,
    this.seed = 7,
    this.child,
  });

  /// Number of particles. Links cost n², so stay below about 120.
  final int count;

  /// Particle colour.
  final Color color;

  /// Link colour. Defaults to [color].
  final Color? linkColor;

  /// Distance under which two particles are joined.
  final double linkDistance;

  /// Drift speed in logical pixels per second.
  final double speed;

  /// Reach of a touch.
  final double repelRadius;

  /// Strength of a touch.
  final double repelForce;

  /// Particle radius.
  final double particleSize;

  /// Seed of the initial layout, so it is the same on every run.
  final int seed;

  /// Foreground content.
  final Widget? child;

  @override
  State<ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<ParticleField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _Swarm _swarm = _Swarm();
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _swarm.seed(widget.count, widget.seed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = Motion.reduced(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(ParticleField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count || oldWidget.seed != widget.seed) {
      _swarm.seed(widget.count, widget.seed);
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // Clamped so a dropped frame cannot fling particles across the screen.
    _swarm.step(dt.clamp(0, 1 / 30), widget);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _swarm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _swarm.touch = e.localPosition,
    onPointerMove: (e) => _swarm.touch = e.localPosition,
    onPointerHover: (e) => _swarm.touch = e.localPosition,
    onPointerUp: (_) => _swarm.touch = null,
    onPointerCancel: (_) => _swarm.touch = null,
    behavior: HitTestBehavior.translucent,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _FieldPainter(_swarm, widget)),
          ),
        ),
        ?widget.child,
      ],
    ),
  );
}

class _Swarm extends ChangeNotifier {
  /// Positions are stored as fractions until the first paint gives a size.
  List<Offset> positions = [];
  List<Offset> _drift = [];
  List<Offset> _push = [];
  Size size = Size.zero;
  Offset? touch;

  void seed(int count, int seed) {
    final random = math.Random(seed);
    positions = [
      for (var i = 0; i < count; i++)
        Offset(random.nextDouble(), random.nextDouble()),
    ];
    _drift = [
      for (var i = 0; i < count; i++)
        Offset.fromDirection(
          random.nextDouble() * math.pi * 2,
          0.4 + random.nextDouble() * 0.6,
        ),
    ];
    _push = List.filled(count, Offset.zero, growable: true);
    size = Size.zero;
  }

  void resize(Size next) {
    if (next == size || next.isEmpty) return;
    final from = size.isEmpty ? const Size(1, 1) : size;
    for (var i = 0; i < positions.length; i++) {
      positions[i] = Offset(
        positions[i].dx / from.width * next.width,
        positions[i].dy / from.height * next.height,
      );
    }
    size = next;
  }

  void step(double dt, ParticleField config) {
    if (size.isEmpty) return;
    for (var i = 0; i < positions.length; i++) {
      final point = touch;
      if (point != null) {
        final away = positions[i] - point;
        final d = away.distance;
        if (d < config.repelRadius && d > 0.1) {
          _push[i] +=
              away / d * config.repelForce * (1 - d / config.repelRadius) * dt;
        }
      }
      _push[i] *= math.exp(-2.6 * dt);
      final p = positions[i] + (_drift[i] * config.speed + _push[i]) * dt;
      // Wrap with a margin so links do not snap at the edges.
      const m = 12.0;
      positions[i] = Offset(
        (p.dx + m) % (size.width + 2 * m) - m,
        (p.dy + m) % (size.height + 2 * m) - m,
      );
    }
    notifyListeners();
  }
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.swarm, this.config) : super(repaint: swarm);

  final _Swarm swarm;
  final ParticleField config;

  @override
  void paint(Canvas canvas, Size size) {
    swarm.resize(size);
    canvas.clipRect(Offset.zero & size);
    final points = swarm.positions;
    final link = config.linkColor ?? config.color;
    final reach = config.linkDistance * config.linkDistance;
    final line = Paint()..strokeWidth = 1;
    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        final d = (points[i] - points[j]).distanceSquared;
        if (d > reach) continue;
        line.color = link.withValues(alpha: 0.5 * (1 - d / reach));
        canvas.drawLine(points[i], points[j], line);
      }
    }
    final dot = Paint()..color = config.color;
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(p, config.particleSize * (0.7 + (i % 4) * 0.2), dot);
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.config != config;
}
