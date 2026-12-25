import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/space.dart';

/// A flock that folds and stretches like starlings before they roost.
///
/// No bird knows the shape of the flock. Each only keeps its distance, matches
/// its neighbours and stays with them. A finger is a hawk.
class Murmuration extends StatefulWidget {
  /// Creates a flock that fills its box.
  const Murmuration({
    super.key,
    this.count = 900,
    this.color = const Color(0xFF231B2B),
    this.speed = 1,
    this.birdSize = 3.6,
    this.togetherness = 1,
    this.child,
  });

  /// Number of birds. A thousand is fine on a phone.
  final int count;

  /// Colour of the birds. Those further away are fainter.
  final Color color;

  /// Speed of flight.
  final double speed;

  /// Wing length in logical pixels.
  final double birdSize;

  /// How tightly the flock keeps together, from 0 to 2.
  final double togetherness;

  /// What is behind the flock.
  final Widget? child;

  @override
  State<Murmuration> createState() => _MurmurationState();
}

class _MurmurationState extends State<Murmuration>
    with MotionTickers, SceneClock {
  late Float32List _p, _v, _phase;
  final Map<int, List<int>> _cells = {};
  Offset? _hawk;
  double _alarm = 0;

  // The flock lives in a box of its own, about 300 units wide, so that it
  // behaves the same at every size of screen.
  static const _cell = 26.0;
  static const _cruise = 74.0;

  int get _n => widget.count.clamp(1, 2000);

  @override
  void initState() {
    super.initState();
    _hatch();
  }

  void _hatch() {
    final random = math.Random(5);
    _p = Float32List(_n * 3);
    _v = Float32List(_n * 3);
    _phase = Float32List(_n);
    for (var i = 0; i < _n; i++) {
      final a = random.nextDouble() * math.pi * 2;
      final r = math.sqrt(random.nextDouble());
      _p[i * 3] = math.cos(a) * r * 95 - 20;
      _p[i * 3 + 1] = math.sin(a) * r * 48 - 10;
      _p[i * 3 + 2] = (random.nextDouble() - 0.5) * 80;
      _v[i * 3] = _cruise * (0.8 + 0.2 * random.nextDouble());
      _v[i * 3 + 1] = random.nextDouble() * 20 - 10;
      _phase[i] = random.nextDouble() * 6.28;
    }
    // Long enough for the scattered start to find its shape.
    for (var i = 0; i < 160; i++) {
      _fly(1 / 40, i / 40);
    }
  }

  @override
  double get pace => widget.speed;

  @override
  void didUpdateWidget(Murmuration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) _hatch();
    wake();
  }

  double _air = 160 / 40;

  @override
  void advance(double dt) {
    _air += dt;
    _fly(dt, _air);
  }

  int _key(double x, double y, double z) =>
      ((x / _cell).floor() + 64) +
      ((y / _cell).floor() + 64) * 128 +
      ((z / _cell).floor() + 64) * 16384;

  void _fly(double dt, double t) {
    for (final cell in _cells.values) {
      cell.clear();
    }
    for (var i = 0; i < _n; i++) {
      final o = i * 3;
      (_cells[_key(_p[o], _p[o + 1], _p[o + 2])] ??= []).add(i);
    }
    // The roost they circle wanders on a slow, never quite repeating path.
    final gx = 46 * math.sin(t * 0.47) + 20 * math.sin(t * 1.13 + 1);
    final gy = -24 + 28 * math.sin(t * 0.61 + 0.6) + 12 * math.cos(t * 1.37);
    final gz = 30 * math.sin(t * 0.39 + 2);
    final hawk = _hawk;
    _alarm += ((hawk == null ? 0 : 1) - _alarm) * math.min(1, dt * 5);
    final pull = 0.3 + 0.5 * widget.togetherness;

    for (var i = 0; i < _n; i++) {
      final o = i * 3;
      final x = _p[o], y = _p[o + 1], z = _p[o + 2];
      final vx = _v[o], vy = _v[o + 1], vz = _v[o + 2];
      var n = 0;
      var mx = 0.0, my = 0.0, mz = 0.0;
      var hx = 0.0, hy = 0.0, hz = 0.0;
      var sx = 0.0, sy = 0.0, sz = 0.0;
      final kx = (x / _cell).floor() + 64, ky = (y / _cell).floor() + 64;
      final kz = (z / _cell).floor() + 64;
      // Starlings watch about seven neighbours, however near those are.
      search:
      for (var c = 0; c < 27; c++) {
        final cell =
            _cells[(kx + const [0, 1, -1][c % 3]) +
                (ky + const [0, 1, -1][c ~/ 3 % 3]) * 128 +
                (kz + const [0, 1, -1][c ~/ 9]) * 16384];
        if (cell == null || cell.isEmpty) continue;
        final from = i * 13 % cell.length;
        for (var q = 0; q < math.min(cell.length, 6); q++) {
          final j = cell[(from + q) % cell.length];
          if (j == i) continue;
          final u = j * 3;
          final dx = _p[u] - x, dy = _p[u + 1] - y, dz = _p[u + 2] - z;
          final d2 = dx * dx + dy * dy + dz * dz + 0.01;
          mx += dx;
          my += dy;
          mz += dz;
          hx += _v[u];
          hy += _v[u + 1];
          hz += _v[u + 2];
          if (d2 < 240) {
            final k = 1 / d2;
            sx -= dx * k;
            sy -= dy * k;
            sz -= dz * k;
          }
          if (++n >= 9) break search;
        }
      }
      var ax = (gx - x) * pull, ay = (gy - y) * pull * 1.3;
      var az = (gz - z) * pull;
      if (n > 0) {
        ax += mx / n * 1.1 + (hx / n - vx) * 2.6 + sx * 560;
        ay += my / n * 1.1 + (hy / n - vy) * 2.6 + sy * 560;
        az += mz / n * 1.1 + (hz / n - vz) * 2.6 + sz * 560;
      }
      // Turns back before leaving the frame, harder the further out it is.
      if (x.abs() > 92) ax -= (x - 92 * x.sign) * 9;
      if (y > 62) ay -= (y - 62) * 9;
      if (y < -120) ay -= (y + 120) * 9;
      if (hawk != null) {
        final dx = x - hawk.dx, dy = y - hawk.dy;
        final d2 = dx * dx + dy * dy + 40;
        if (d2 < 9000) {
          final k = 62000 * _alarm / d2 / math.sqrt(d2);
          ax += dx * k * 4;
          ay += dy * k * 4;
        }
      }
      var nx = vx + ax * dt, ny = vy + ay * dt, nz = vz + az * dt;
      final s = math.sqrt(nx * nx + ny * ny + nz * nz) + 0.001;
      // Birds cannot hover or race: speed eases back to cruising.
      final want =
          s + (_cruise * (1 + 0.35 * _alarm) - s) * math.min(1, dt * 3);
      final k = want.clamp(38.0, 150.0) / s;
      nx *= k;
      ny *= k;
      nz *= k;
      _v[o] = nx;
      _v[o + 1] = ny;
      _v[o + 2] = nz;
      _p[o] = (x + nx * dt).clamp(-900.0, 900.0);
      _p[o + 1] = (y + ny * dt).clamp(-900.0, 900.0);
      _p[o + 2] = (z + nz * dt).clamp(-400.0, 400.0);
      _phase[i] += dt * (15 + 5 * (i % 5) / 5);
    }
  }

  Offset _place(Offset p, Size size) =>
      (p - size.center(Offset.zero)) / (size.shortestSide / 300);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _hawk = _place(e.localPosition, box.biggest),
      onPointerMove: (e) => _hawk = _place(e.localPosition, box.biggest),
      onPointerUp: (_) => _hawk = null,
      onPointerCancel: (_) => _hawk = null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ?widget.child,
          ClipRect(
            child: RepaintBoundary(
              child: CustomPaint(painter: _FlockPainter(this, widget, frame)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _FlockPainter extends CustomPainter {
  _FlockPainter(this.flock, this.config, Listenable frame)
    : super(repaint: frame);
  final _MurmurationState flock;
  final Murmuration config;
  final Camera3 _camera = Camera3(distance: 420);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 300;
    final c = size.center(Offset.zero);
    const levels = 4;
    final n = flock._n;
    // Two strokes per bird: a pair of wings, seen from wherever it flies.
    final wings = List.generate(levels, (_) => <double>[]);
    for (var i = 0; i < n; i++) {
      final o = i * 3;
      final z = flock._p[o + 2];
      _camera.project(flock._p[o], flock._p[o + 1], z);
      final x = c.dx + _camera.sx * unit, y = c.dy + _camera.sy * unit;
      final vx = flock._v[o], vy = flock._v[o + 1];
      final l = math.sqrt(vx * vx + vy * vy) + 0.001;
      final fx = vx / l, fy = vy / l;
      final span = config.birdSize * _camera.scale;
      final flap = math.sin(flock._phase[i]);
      final back = span * 0.38;
      final lift = span * 0.45 * flap;
      // Banking birds show their full wings, which darkens the flock in waves.
      final open = span * (0.45 + 0.55 * (vy.abs() / l));
      final out = wings[((z + 90) / 180 * levels).floor().clamp(0, levels - 1)];
      for (final side in const [-1.0, 1.0]) {
        out
          ..add(x + fx * span * 0.22)
          ..add(y + fy * span * 0.22)
          ..add(x - fx * back - fy * open * side)
          ..add(y - fy * back + fx * open * side - lift);
      }
    }
    for (final (i, points) in wings.indexed) {
      if (points.isEmpty) continue;
      final near = (i + 1) / levels;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.fromList(points),
        Paint()
          ..color = config.color.withValues(alpha: 0.45 + 0.5 * near)
          ..strokeWidth = config.birdSize * (0.24 + 0.14 * near)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_FlockPainter old) => old.config != config;
}
