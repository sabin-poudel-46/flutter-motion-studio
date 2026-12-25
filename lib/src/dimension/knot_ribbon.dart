import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/space.dart';

/// A glossy tube tied into a mathematical knot.
///
/// It winds [windings] times round and [loops] times through. Change either and
/// the tube retraces itself into the new knot. Drag to turn it.
class KnotRibbon extends StatefulWidget {
  /// Creates a knot that fits its box.
  const KnotRibbon({
    super.key,
    this.windings = 2,
    this.loops = 3,
    this.thickness = 0.3,
    this.colors = const [
      Color(0xFF2B50E0),
      Color(0xFFEE6A3C),
      Color(0xFFF3C25B),
    ],
    this.gloss = 0.8,
    this.idleSpin = 0.5,
    this.semanticLabel,
  });

  /// Times the tube goes round the middle.
  final int windings;

  /// Times it passes through the hole.
  final int loops;

  /// Radius of the tube, where 1 is the radius of the ring it wraps.
  final double thickness;

  /// Colours along the tube, joined end to end.
  final List<Color> colors;

  /// Strength of the highlight, from 0 to 1.
  final double gloss;

  /// Turning speed when left alone, in radians per second.
  final double idleSpin;

  /// Accessibility label. Without one it is treated as decoration.
  final String? semanticLabel;

  @override
  State<KnotRibbon> createState() => _KnotRibbonState();
}

class _KnotRibbonState extends State<KnotRibbon>
    with MotionTickers, SceneClock {
  final Spin _spin = Spin(yaw: 0.3, pitch: 0.42);
  late (int, int) _from = (widget.windings, widget.loops);
  late (int, int) _to = _from;
  double _change = 1;

  @override
  bool get awake =>
      widget.idleSpin != 0 ||
      _change < 1 ||
      _spin.held ||
      _spin.yawRate.abs() > 0.004 ||
      (_spin.pitch - 0.42).abs() > 0.002;

  @override
  void didUpdateWidget(KnotRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = (widget.windings, widget.loops);
    if (next != _to) {
      // Halfway through a change, carry on from whichever knot is nearer.
      if (_change > 0.5) _from = _to;
      _to = next;
      _change = 0;
    }
    wake();
  }

  @override
  void advance(double dt) {
    _change = math.min(1, _change + dt / 1.5);
    _spin.step(dt, idle: widget.idleSpin, level: 0.42);
  }

  @override
  void settle() => _change = 1;

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    image: widget.semanticLabel != null,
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
          painter: _KnotPainter(this, widget, frame),
        ),
      ),
    ),
  );
}

class _KnotPainter extends CustomPainter {
  _KnotPainter(this.knot, this.config, Listenable frame)
    : super(repaint: frame);
  final _KnotRibbonState knot;
  final KnotRibbon config;

  static const _along = 260, _around = 16;
  static const _vertices = _along * _around;
  final Camera3 _camera = Camera3();
  final Float32List _positions = Float32List(_vertices * 2);
  final Float32List _depth = Float32List(_vertices);
  final Int32List _tints = Int32List(_vertices);
  final Float64List _spine = Float64List(_along * 3);

  void _curve((int, int) kind, double u, List<double> out) {
    final (p, q) = kind;
    final a = u * math.pi * 2;
    final r = 1 + 0.42 * math.cos(q * a);
    out[0] = r * math.cos(p * a);
    out[1] = r * math.sin(p * a);
    out[2] = 0.42 * math.sin(q * a);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = Curves.easeInOutCubic.transform(knot._change);
    final a = [0.0, 0.0, 0.0], b = [0.0, 0.0, 0.0];
    for (var i = 0; i < _along; i++) {
      final u = i / _along;
      _curve(knot._from, u, a);
      _curve(knot._to, u, b);
      for (var d = 0; d < 3; d++) {
        _spine[i * 3 + d] = a[d] + (b[d] - a[d]) * k;
      }
    }
    final thick = config.thickness * (1 - 0.35 * math.sin(k * math.pi));
    final unit = size.shortestSide * 0.44 / (1.42 + thick);
    final c = size.center(Offset(0, -unit * 0.08));
    _camera
      ..distance = unit * 6
      ..aim(knot._spin.yaw, knot._spin.pitch, 0.22);

    // Soft shadow on an imagined floor.
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, unit * 1.72),
        width: unit * 2.3,
        height: unit * 0.24,
      ),
      Paint()
        ..color = const Color(0x38182448)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * 0.13),
    );

    // Light from the upper left, slightly in front.
    const lx = -0.42, ly = -0.72, lz = 0.55;
    // Half way between light and eye, for the highlight.
    final hl = math.sqrt(lx * lx + ly * ly + (lz + 1) * (lz + 1));
    final hx = lx / hl, hy = ly / hl, hz = (lz + 1) / hl;
    // The frame is carried along without twisting, then the small mismatch
    // where the ends meet is spread over the whole length.
    var nx = 0.0, ny = 0.0, nz = 1.0;
    final normals = Float64List(_along * 3), sides = Float64List(_along * 3);
    double at(int i, int d) => _spine[(i % _along) * 3 + d];
    for (var i = 0; i < _along; i++) {
      var tx = at(i + 1, 0) - at(i - 1 + _along, 0);
      var ty = at(i + 1, 1) - at(i - 1 + _along, 1);
      var tz = at(i + 1, 2) - at(i - 1 + _along, 2);
      final l = math.sqrt(tx * tx + ty * ty + tz * tz) + 1e-9;
      tx /= l;
      ty /= l;
      tz /= l;
      final dot = nx * tx + ny * ty + nz * tz;
      nx -= tx * dot;
      ny -= ty * dot;
      nz -= tz * dot;
      final m = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9;
      nx /= m;
      ny /= m;
      nz /= m;
      normals
        ..[i * 3] = nx
        ..[i * 3 + 1] = ny
        ..[i * 3 + 2] = nz;
      sides
        ..[i * 3] = ty * nz - tz * ny
        ..[i * 3 + 1] = tz * nx - tx * nz
        ..[i * 3 + 2] = tx * ny - ty * nx;
    }
    final colors = config.colors;
    for (var i = 0; i < _along; i++) {
      final s = i / _along * colors.length;
      final e = s - s.floor();
      final base = Color.lerp(
        colors[s.floor() % colors.length],
        colors[(s.floor() + 1) % colors.length],
        e * e * (3 - 2 * e),
      )!;
      for (var j = 0; j < _around; j++) {
        final w = j / _around * math.pi * 2;
        final cw = math.cos(w), sw = math.sin(w);
        final ox = normals[i * 3] * cw + sides[i * 3] * sw;
        final oy = normals[i * 3 + 1] * cw + sides[i * 3 + 1] * sw;
        final oz = normals[i * 3 + 2] * cw + sides[i * 3 + 2] * sw;
        final v = i * _around + j;
        _camera.project(
          (_spine[i * 3] + ox * thick) * unit,
          (_spine[i * 3 + 1] + oy * thick) * unit,
          (_spine[i * 3 + 2] + oz * thick) * unit,
        );
        _positions[v * 2] = c.dx + _camera.sx;
        _positions[v * 2 + 1] = c.dy + _camera.sy;
        _depth[v] = _camera.z;
        _camera.turn(ox, oy, oz);
        final diffuse = math.max(
          0.0,
          _camera.x * lx + _camera.y * ly + _camera.z * lz,
        );
        final shine = math.max(
          0.0,
          _camera.x * hx + _camera.y * hy + _camera.z * hz,
        );
        final spot = math.pow(shine, 42) * config.gloss;
        final fringe =
            math.pow(1 - math.max(0, _camera.z), 3) * 0.22 * config.gloss;
        // Parts further back fall into shade, which separates the strands.
        final far = ((_depth[v] / unit + 1.3) / 2.6).clamp(0.0, 1.0);
        final shade = (0.3 + 0.78 * diffuse) * (0.62 + 0.38 * far);
        int tone(double v) =>
            ((v * shade + spot + fringe).clamp(0.0, 1.0) * 255).round();
        _tints[v] =
            0xFF000000 | tone(base.r) << 16 | tone(base.g) << 8 | tone(base.b);
      }
    }

    // Faces turned away are dropped and the rest drawn from back to front.
    final faces = <(double, int)>[];
    for (var i = 0; i < _along; i++) {
      for (var j = 0; j < _around; j++) {
        final a = i * _around + j;
        final b = i * _around + (j + 1) % _around;
        final d = (i + 1) % _along * _around + j;
        final ax = _positions[a * 2], ay = _positions[a * 2 + 1];
        final cross =
            (_positions[b * 2] - ax) * (_positions[d * 2 + 1] - ay) -
            (_positions[b * 2 + 1] - ay) * (_positions[d * 2] - ax);
        if (cross < 0) continue;
        faces.add((_depth[a] + _depth[b] + _depth[d], a));
      }
    }
    faces.sort((p, q) => p.$1.compareTo(q.$1));
    final indices = Uint16List(faces.length * 6);
    var o = 0;
    for (final (_, a) in faces) {
      final i = a ~/ _around, j = a % _around;
      final b = i * _around + (j + 1) % _around;
      final d = (i + 1) % _along * _around + j;
      final e = (i + 1) % _along * _around + (j + 1) % _around;
      indices
        ..[o++] = a
        ..[o++] = b
        ..[o++] = d
        ..[o++] = b
        ..[o++] = e
        ..[o++] = d;
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      _positions,
      colors: _tints,
      indices: indices,
    );
    canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_KnotPainter old) => old.config != config;
}
