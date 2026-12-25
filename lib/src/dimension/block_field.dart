import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// A field of blocks seen from a corner, rising and falling like water.
///
/// A swell runs through all the time. A tap drops into it and sends a ring of
/// blocks outwards.
class BlockField extends StatefulWidget {
  /// Creates a field that fits its box.
  const BlockField({
    super.key,
    this.blocks = 13,
    this.height = 0.9,
    this.speed = 1,
    this.topColors = const [
      Color(0xFF1C3AA9),
      Color(0xFF3E6BF2),
      Color(0xFFF6F1E4),
      Color(0xFFF2643D),
    ],
    this.gap = 0.1,
    this.zoom = 1,
  });

  /// Blocks along each side.
  final int blocks;

  /// Height of the swell, in block widths.
  final double height;

  /// Speed of the swell.
  final double speed;

  /// Colours of the tops from the lowest block to the highest.
  final List<Color> topColors;

  /// Space between blocks, from 0 to 0.5 of their width.
  final double gap;

  /// Magnification. 1 shows the whole field, more lets it run off the edges.
  final double zoom;

  @override
  State<BlockField> createState() => _BlockFieldState();
}

class _Ring {
  _Ring(this.x, this.y);
  final double x, y;
  double age = 0;
}

class _BlockFieldState extends State<BlockField>
    with MotionTickers, SceneClock {
  final List<_Ring> _rings = [];
  double _swell = 2;

  @override
  bool get awake => widget.speed > 0 || _rings.isNotEmpty;

  @override
  void didUpdateWidget(BlockField oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) {
    _swell += dt * widget.speed;
    for (final r in _rings) {
      r.age += dt;
    }
    _rings.removeWhere((r) => r.age > 3.4);
  }

  @override
  void settle() => _rings.clear();

  double heightAt(double x, double y) {
    final n = widget.blocks;
    final u = x / n, v = y / n;
    var h =
        0.55 * math.sin(u * 5.2 + _swell * 1.05) +
        0.45 * math.sin(v * 6.1 - _swell * 0.8 + 1) +
        0.3 * math.sin((u + v) * 4.3 + _swell * 0.6);
    for (final r in _rings) {
      final d = math.sqrt(math.pow(x - r.x, 2) + math.pow(y - r.y, 2));
      final front = r.age * 7.5;
      final w = (d - front) / 1.5;
      final fade = math.exp(-r.age * 1.1) * math.min(1, r.age * 6);
      h += 2.7 * math.exp(-w * w * 0.5) * math.cos(w * 1.5) * fade;
    }
    return h * widget.height;
  }

  void _drop(Offset at, Size size) {
    if (still) return;
    final s = _FieldPainter.unit(size, widget.blocks) * widget.zoom;
    final p = at - _FieldPainter.origin(size, widget.blocks, s);
    // Undo the projection for the ground plane.
    final a = p.dx / (s * _FieldPainter.cx), b = p.dy / (s * _FieldPainter.cy);
    if (_rings.length > 4) _rings.removeAt(0);
    _rings.add(_Ring((a + b) / 2, (b - a) / 2));
    wake();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _drop(e.localPosition, box.biggest),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FieldPainter(this, widget, frame),
        ),
      ),
    ),
  );
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.field, this.config, Listenable frame)
    : super(repaint: frame);
  final _BlockFieldState field;
  final BlockField config;

  /// Screen distance of one step along either ground axis.
  static const cx = 0.866, cy = 0.5;

  static double unit(Size size, int n) =>
      math.min(size.width / (n * cx * 2), size.height / (n * cy * 2 + 5)) *
      0.98;

  static Offset origin(Size size, int n, double s) {
    return Offset(size.width / 2, (size.height - n * cy * 2 * s) / 2 + s * 0.4);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = config.blocks;
    final s = unit(size, n) * config.zoom;
    final o = origin(size, n, s);
    canvas.clipRect(Offset.zero & size);
    final half = (1 - config.gap.clamp(0.0, 0.5)) / 2;
    final positions = Float32List(n * n * 18 * 2);
    final tints = Int32List(n * n * 18);
    var v = 0;
    void corner(double x, double y, int color) {
      positions[v * 2] = x;
      positions[v * 2 + 1] = y;
      tints[v++] = color;
    }

    final top = config.height * 1.5 + 0.01;
    // From the far corner to the near one, so nearer blocks cover others.
    for (var d = 0; d < n * 2 - 1; d++) {
      for (var i = math.max(0, d - n + 1); i <= math.min(d, n - 1); i++) {
        final j = d - i;
        final x = i + 0.5, y = j + 0.5;
        final h = field.heightAt(x, y);
        final px = o.dx + (x - y) * cx * s;
        final py = o.dy + (x + y) * cy * s - h * s;
        final w = half * 2 * cx * s, t = half * 2 * cy * s;
        final foot = o.dy + (x + y) * cy * s + s * (top + 1.1);
        final level =
            ((h / top + 1) / 2).clamp(0.0, 1.0) * (config.topColors.length - 1);
        final k = math.min(level.floor(), config.topColors.length - 2);
        final color = Color.lerp(
          config.topColors[math.max(0, k)],
          config.topColors[math.max(0, k) + 1],
          level - k,
        )!;
        Color dark(double by) =>
            Color.lerp(color, const Color(0xFF0A1238), by)!;
        final lid = color.toARGB32();
        final left = dark(0.34).toARGB32(), right = dark(0.6).toARGB32();
        // Sides sink into the same shade, which reads as depth between blocks.
        final deep = dark(0.86).toARGB32();
        corner(px, py - t, lid);
        corner(px + w, py, lid);
        corner(px, py + t, lid);
        corner(px, py - t, lid);
        corner(px, py + t, lid);
        corner(px - w, py, lid);
        for (final (sx, c) in [(-w, left), (w, right)]) {
          corner(px + sx, py, c);
          corner(px, py + t, c);
          corner(px, foot + t, deep);
          corner(px + sx, py, c);
          corner(px, foot + t, deep);
          corner(px + sx, foot, deep);
        }
      }
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      colors: tints,
    );
    canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.config != config;
}
