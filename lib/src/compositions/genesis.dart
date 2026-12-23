import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/noise.dart';
import '../core/particles.dart';
import '../core/space.dart';

/// The body that forms in a [Genesis].
enum GenesisSolid {
  /// Four faces.
  tetrahedron,

  /// Six square faces.
  cube,

  /// Eight faces.
  octahedron,

  /// Twenty faces.
  icosahedron,
}

/// A spark that bursts, gathers into a solid body and dissolves.
///
/// Matter falls in, ignites and flies apart. It slows, swirls and settles on
/// the edges and faces of a solid, which hangs in the light for a while and
/// then goes up as dust. Drag to turn it at any time.
class Genesis extends StatefulWidget {
  /// Creates a sequence that fills its box.
  const Genesis({
    super.key,
    this.solid = GenesisSolid.icosahedron,
    this.particles = 2600,
    this.colors = const [
      Color(0xFFFFF1D0),
      Color(0xFFFFB057),
      Color(0xFFFF5B4A),
      Color(0xFF6E5BFF),
    ],
    this.intensity = 1,
    this.speed = 1,
    this.loop = true,
    this.replay,
    this.onArrived,
  });

  /// What it becomes.
  final GenesisSolid solid;

  /// Number of particles.
  final int particles;

  /// Colours from the hottest to the coolest.
  final List<Color> colors;

  /// Brightness.
  final double intensity;

  /// Playback rate.
  final double speed;

  /// Whether it begins again after dissolving. Otherwise the solid stays.
  final bool loop;

  /// A new value plays the sequence from the start.
  final Object? replay;

  /// Called when the solid is complete.
  final VoidCallback? onArrived;

  @override
  State<Genesis> createState() => _GenesisState();
}

class _GenesisState extends State<Genesis>
    with SingleTickerProviderStateMixin, SceneClock, StoryClock {
  static const _burst = 1.25, _gather = 3.1, _whole = 5.6, _leave = 8.4;
  static const _end = 11.2;

  final Spin _spin = Spin(yaw: 0.4, pitch: 0.36);
  late ParticlePool _pool;
  late List<double> _way, _goal, _seed;
  List<List<double>> _corners = const [];
  List<(int, int)> _edges = const [];
  List<List<int>> _faces = const [];

  @override
  void initState() {
    super.initState();
    _form();
  }

  @override
  double get pace => widget.speed;

  @override
  double get length => _whole;

  @override
  bool get lingers => true;

  @override
  void arrived() => widget.onArrived?.call();

  @override
  void didUpdateWidget(Genesis oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.solid != widget.solid ||
        oldWidget.particles != widget.particles) {
      _form();
    }
    if (oldWidget.replay != widget.replay) restart();
    wake();
  }

  @override
  void advance(double dt) {
    super.advance(dt);
    _spin.step(dt, idle: 0.55, level: 0.36);
    if (time > _end && widget.loop) restart();
  }

  void _form() {
    final g = (1 + math.sqrt(5)) / 2;
    _corners = [
      for (final c in switch (widget.solid) {
        GenesisSolid.tetrahedron => [
          [1, 1, 1], [1, -1, -1], [-1, 1, -1], [-1, -1, 1], //
        ],
        GenesisSolid.cube => [
          for (var i = 0; i < 8; i++)
            [i & 1 == 0 ? -1 : 1, i & 2 == 0 ? -1 : 1, i & 4 == 0 ? -1 : 1],
        ],
        GenesisSolid.octahedron => [
          [1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], //
          [0, 0, -1],
        ],
        GenesisSolid.icosahedron => [
          for (final a in [-1, 1])
            for (final b in [-g, g]) ...[
              [0, a, b],
              [a, b, 0],
              [b, 0, a],
            ],
        ],
      })
        () {
          final l = math.sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]);
          return [c[0] / l, c[1] / l, c[2] / l];
        }(),
    ];
    double apart(int a, int b) {
      final p = _corners[a], q = _corners[b];
      return math.sqrt(
        math.pow(p[0] - q[0], 2) +
            math.pow(p[1] - q[1], 2) +
            math.pow(p[2] - q[2], 2),
      );
    }

    // Corners next to each other are joined; triples of those are faces.
    var side = double.infinity;
    for (var i = 1; i < _corners.length; i++) {
      side = math.min(side, apart(0, i));
    }
    bool joined(int a, int b) => (apart(a, b) - side).abs() < 0.01;
    final n = _corners.length;
    _edges = [
      for (var a = 0; a < n; a++)
        for (var b = a + 1; b < n; b++)
          if (joined(a, b)) (a, b),
    ];
    _faces = widget.solid == GenesisSolid.cube
        ? const [
            [0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], //
            [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5],
          ]
        : [
            for (final (a, b) in _edges)
              for (var c = b + 1; c < n; c++)
                if (joined(a, c) && joined(b, c)) [a, b, c],
          ];

    final random = math.Random(12);
    final count = math.max(10, widget.particles);
    _pool = ParticlePool(count);
    _way = List.filled(count * 3, 0);
    _goal = List.filled(count * 3, 0);
    _seed = [for (var i = 0; i < count; i++) random.nextDouble()];
    for (var i = 0; i < count; i++) {
      final y = 1 - 2 * random.nextDouble();
      final r = math.sqrt(1 - y * y), a = random.nextDouble() * math.pi * 2;
      _way
        ..[i * 3] = math.cos(a) * r
        ..[i * 3 + 1] = y
        ..[i * 3 + 2] = math.sin(a) * r;
      if (i % 10 < 6) {
        final (p, q) = _edges[random.nextInt(_edges.length)];
        final t = random.nextDouble();
        for (var d = 0; d < 3; d++) {
          _goal[i * 3 + d] =
              _corners[p][d] * (1 - t) +
              _corners[q][d] * t +
              (random.nextDouble() - 0.5) * 0.022;
        }
      } else {
        final face = _faces[random.nextInt(_faces.length)];
        final u = random.nextDouble(), v = random.nextDouble();
        final flip = face.length == 3 && u + v > 1;
        final s = flip ? 1 - u : u, t = flip ? 1 - v : v;
        final o = _corners[face.first];
        final p = _corners[face[1]], q = _corners[face.last];
        for (var d = 0; d < 3; d++) {
          _goal[i * 3 + d] = o[d] + (p[d] - o[d]) * s + (q[d] - o[d]) * t;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onPanStart: (_) => _spin.held = true,
    onPanUpdate: (d) => _spin.drag(d.delta.dx, d.delta.dy),
    onPanEnd: (d) => _spin.fling(
      d.velocity.pixelsPerSecond.dx,
      d.velocity.pixelsPerSecond.dy,
    ),
    onPanCancel: () => _spin.held = false,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GenesisPainter(this, widget, frame),
      ),
    ),
  );
}

class _GenesisPainter extends CustomPainter {
  _GenesisPainter(this.scene, this.config, Listenable frame)
    : super(repaint: frame);
  final _GenesisState scene;
  final Genesis config;
  final Camera3 _camera = Camera3();
  final SmoothNoise _noise = SmoothNoise(8);

  Color _heat(double t) {
    final s = t.clamp(0.0, 1.0) * (config.colors.length - 1);
    final i = math.min(s.floor(), config.colors.length - 1);
    return Color.lerp(
      config.colors[i],
      config.colors[math.min(i + 1, config.colors.length - 1)],
      s - i,
    )!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final t = scene.time;
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.33;
    final power = config.intensity;
    _camera
      ..distance = r * 5
      ..aim(scene._spin.yaw, scene._spin.pitch);
    final since = t - _GenesisState._burst;
    final whole = scene.part(4.6, _GenesisState._whole);
    final leaving = !config.loop
        ? 0.0
        : ((t - _GenesisState._leave) / 2.6).clamp(0.0, 1.0);

    // A light in the middle: gathers, flashes over, then rests in the solid.
    final charge = scene.part(0.1, _GenesisState._burst, Curves.easeInCubic);
    final flash = since < 0 ? 0.0 : math.exp(-since * 2.6);
    final rest = 0.3 * whole * (1 - leaving);
    void light(double radius, double alpha, Color inner, Color outer) {
      if (alpha <= 0.003 || radius <= 0) return;
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            c,
            radius,
            [
              inner.withValues(alpha: (alpha * power).clamp(0, 1)),
              outer.withValues(alpha: (alpha * 0.32 * power).clamp(0, 1)),
              outer.withValues(alpha: 0),
            ],
            const [0, 0.35, 1],
          ),
      );
    }

    if (since < 0) {
      light(r * (0.1 + 0.5 * charge), charge, _heat(0), _heat(0.4));
      light(r * 0.06 * (0.4 + charge), 1, const Color(0xFFFFFFFF), _heat(0));
    } else {
      light(r * (0.9 + 1.7 * (1 - flash)), flash * 0.9, _heat(0.1), _heat(0.6));
    }
    light(r * 1.7, rest, _heat(0.55), _heat(0.9));
    // One thin front runs ahead of the burst.
    if (since > 0 && since < 1.5) {
      final u = Curves.easeOutCubic.transform(since / 1.5);
      canvas.drawCircle(
        c,
        r * 3 * u,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05 * (1 - u)
          ..blendMode = BlendMode.plus
          ..color = _heat(
            0.3,
          ).withValues(alpha: (0.6 * (1 - u) * power).clamp(0, 1)),
      );
    }

    if (whole > 0) _body(canvas, c, r, whole, leaving);

    final pool = scene._pool;
    final n = pool.count;
    final gatherSpan = _GenesisState._whole - _GenesisState._gather;
    for (var i = 0; i < n; i++) {
      final seed = scene._seed[i];
      final wx = scene._way[i * 3];
      final wy = scene._way[i * 3 + 1];
      final wz = scene._way[i * 3 + 2];
      double x, y, z, alpha, heat;
      var grain = 1.0;
      if (since < 0) {
        // Falls in along a spiral, faster and faster.
        final start = seed * 0.55;
        final u = ((t / _GenesisState._burst - start) / (1 - start)).clamp(
          0.0,
          1.0,
        );
        final d = 1.9 * (1 - u * u * u);
        final a = u * u * 2.6;
        x = (wx * math.cos(a) - wz * math.sin(a)) * d;
        z = (wx * math.sin(a) + wz * math.cos(a)) * d;
        y = wy * d;
        alpha =
            math.min(1, u * 5) * (i % 3 == 0 ? 0.8 : 0) * (1 - u * u * u * u);
        heat = 0.9 - u * 0.9;
      } else {
        // Thrown out, braked by the air, stirred, and called back to its place.
        final far = 0.4 + 1.05 * math.pow(seed, 0.8);
        final d = far * (1 - math.exp(-since * 2.4));
        final stir = (1 - math.exp(-since * 0.9)) * 0.42;
        final a = stir * 1.3 * (1 + seed);
        final s = 1.4;
        final bx = wx * math.cos(a) - wz * math.sin(a);
        final bz = wx * math.sin(a) + wz * math.cos(a);
        x = bx * d + stir * _noise.at(bx * s + 3, wy * s, t * 0.35);
        y = wy * d + stir * _noise.at(wy * s + 13, bz * s, t * 0.35);
        z = bz * d + stir * _noise.at(bz * s + 23, bx * s, t * 0.35);
        final own = _GenesisState._gather + seed * gatherSpan * 0.45;
        final u = ((t - own) / (gatherSpan * 0.55)).clamp(0.0, 1.0);
        final k = u * u * u * (u * (u * 6 - 15) + 10);
        x += (scene._goal[i * 3] - x) * k;
        y += (scene._goal[i * 3 + 1] - y) * k;
        z += (scene._goal[i * 3 + 2] - z) * k;
        heat =
            math.min(1, since * 0.55) * (0.3 + 0.5 * seed) * (1 - k) +
            (0.2 + 0.55 * (y * 0.5 + 0.5)) * k;
        alpha = 0.95;
        if (leaving > 0) {
          // Comes away from the top down and rises.
          final order = (y * 0.5 + 0.5) * 0.45 + seed * 0.15;
          final v = ((leaving - order) / 0.4).clamp(0.0, 1.0);
          final e = v * v;
          x += e * 1.1 * _noise.at(x * 2 + 5, y * 2, t * 0.5) * 2;
          y -= e * 1.5;
          z += e * 1.1 * _noise.at(z * 2 + 9, y * 2, t * 0.5) * 2;
          alpha *= 1 - v;
          grain = 1 - 0.5 * v;
        }
      }
      _camera.project(x * r, y * r, z * r);
      final near = ((_camera.z / r + 1.4) / 2.8).clamp(0.0, 1.0);
      final spark = 0.8 + 0.2 * math.sin(t * 5 + seed * 40);
      pool
        ..x[i] = c.dx + _camera.sx
        ..y[i] = c.dy + _camera.sy
        ..size[i] =
            r * (0.036 + 0.036 * seed * seed) * _camera.scale * grain +
            flash * r * 0.02
        ..alpha[i] = (alpha * (0.5 + 0.5 * near) * spark * power).clamp(0, 1)
        ..color[i] = Color.lerp(
          _heat(heat),
          const Color(0xFFFFFFFF),
          flash * 0.7,
        )!.toARGB32();
    }
    pool.draw(canvas, shape: ParticleShape.glow, blend: BlendMode.plus);
  }

  /// Panes and edges of the finished solid.
  void _body(Canvas canvas, Offset c, double r, double whole, double leaving) {
    final show = Curves.easeInOut.transform(whole) * math.pow(1 - leaving, 3);
    if (show < 0.004) return;
    final corners = [
      for (final p in scene._corners)
        () {
          _camera.project(p[0] * r, p[1] * r, p[2] * r);
          return (c + Offset(_camera.sx, _camera.sy), _camera.z);
        }(),
    ];
    // A sheen travels round, so that panes light up one after another.
    for (final face in scene._faces) {
      var x = 0.0, y = 0.0, z = 0.0;
      for (final i in face) {
        x += scene._corners[i][0];
        y += scene._corners[i][1];
        z += scene._corners[i][2];
      }
      _camera.turn(x, y, z);
      final l = math.sqrt(x * x + y * y + z * z);
      final lit = (-0.5 * _camera.x - 0.62 * _camera.y + 0.6 * _camera.z) / l;
      final pane = math.pow(math.max(0.0, lit), 3.0);
      canvas.drawPath(
        Path()..addPolygon([for (final i in face) corners[i].$1], true),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = _heat(
            0.75 - 0.5 * pane,
          ).withValues(alpha: (show * (0.035 + 0.3 * pane)).clamp(0, 1)),
      );
    }
    for (final (index, (a, b)) in scene._edges.indexed) {
      final near = ((corners[a].$2 + corners[b].$2) / r / 2 + 1) / 2;
      // Edges draw themselves from one end.
      final u = ((whole * 1.6 - index / scene._edges.length * 0.6)).clamp(0, 1);
      canvas.drawLine(
        corners[a].$1,
        Offset.lerp(corners[a].$1, corners[b].$1, u.toDouble())!,
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeWidth = r * 0.0085
          ..strokeCap = StrokeCap.round
          ..color = _heat(
            0.2,
          ).withValues(alpha: (show * (0.12 + 0.6 * near * near)).clamp(0, 1)),
      );
    }
  }

  @override
  bool shouldRepaint(_GenesisPainter old) => old.config != config;
}
