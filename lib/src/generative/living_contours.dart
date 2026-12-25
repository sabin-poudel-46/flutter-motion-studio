import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';

/// A survey map of land that is slowly on the move.
///
/// Contour lines slide as hills rise and sink. Press to push up a hill of your
/// own. Summits are marked with their height.
class LivingContours extends StatefulWidget {
  /// Creates a map that fills its box.
  const LivingContours({
    super.key,
    this.seed = 5,
    this.levels = 15,
    this.scale = 170,
    this.speed = 1,
    this.lift = 0.55,
    this.showSummits = true,
    this.lineColor = const Color(0xFFB4713C),
    this.lowColor = const Color(0xFFCFE3DC),
    this.highColor = const Color(0xFFF6E8C6),
    this.labelStyle = const TextStyle(fontSize: 10.5),
  });

  /// Chooses the land.
  final int seed;

  /// Number of contour levels between the lowest and the highest point.
  final int levels;

  /// Typical distance between hills in logical pixels.
  final double scale;

  /// How fast the land changes. Zero holds it still.
  final double speed;

  /// Height of the hill under a finger, where 1 is a full-sized mountain.
  final double lift;

  /// Whether to mark summits.
  final bool showSummits;

  /// Colour of the contour lines.
  final Color lineColor;

  /// Tint of the lowest ground.
  final Color lowColor;

  /// Tint of the highest ground.
  final Color highColor;

  /// Style of the summit heights. Its colour defaults to [lineColor].
  final TextStyle labelStyle;

  @override
  State<LivingContours> createState() => _LivingContoursState();
}

class _Hill {
  _Hill(this.center);
  Offset center;
  double height = 0;
  double velocity = 0;
  bool held = true;
}

class _LivingContoursState extends State<LivingContours>
    with MotionTickers, SceneClock {
  late SmoothNoise _noise = SmoothNoise(widget.seed);
  final Map<int, _Hill> _hills = {};
  final List<_Hill> _sinking = [];

  @override
  bool get awake =>
      widget.speed > 0 || _hills.isNotEmpty || _sinking.isNotEmpty;

  @override
  void didUpdateWidget(LivingContours oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed) _noise = SmoothNoise(widget.seed);
    wake();
  }

  double _age = 0;

  @override
  void advance(double dt) {
    _age += dt * widget.speed;
    void spring(_Hill h) {
      final goal = h.held ? widget.lift : 0.0;
      h
        ..velocity += (60 * (goal - h.height) - 9 * h.velocity) * dt
        ..height += h.velocity * dt;
    }

    _hills.values.forEach(spring);
    _sinking
      ..forEach(spring)
      ..removeWhere((h) => h.height.abs() < 0.004 && h.velocity.abs() < 0.02);
  }

  void _release(PointerEvent e) {
    final hill = _hills.remove(e.pointer);
    if (hill == null) return;
    _sinking.add(hill..held = false);
    if (still) _sinking.clear();
    wake();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        final hill = _hills[e.pointer] = _Hill(e.localPosition);
        if (still) hill.height = widget.lift;
        wake();
      },
      onPointerMove: (e) {
        _hills[e.pointer]?.center = e.localPosition;
        if (still) wake();
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ContourPainter(this, widget, frame),
        ),
      ),
    ),
  );
}

class _ContourPainter extends CustomPainter {
  _ContourPainter(this.land, this.config, Listenable frame)
    : super(repaint: frame);

  final _LivingContoursState land;
  final LivingContours config;

  static const _cell = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    final columns = (size.width / _cell).ceil() + 1;
    final rows = (size.height / _cell).ceil() + 1;
    final heights = Float32List(columns * rows);
    final hills = [...land._hills.values, ...land._sinking];
    final s = 1 / config.scale;
    final age = land._age * 0.11;
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < columns; i++) {
        final x = i * _cell, y = j * _cell;
        var h =
            0.5 +
            0.62 * land._noise.at(x * s, y * s, age) +
            0.17 * land._noise.at(x * s * 2.3 + 7, y * s * 2.3, age * 1.5);
        for (final hill in hills) {
          final dx = x - hill.center.dx, dy = y - hill.center.dy;
          h += hill.height * math.exp(-(dx * dx + dy * dy) / 5200);
        }
        heights[j * columns + i] = h;
      }
    }
    _tint(canvas, heights, columns, rows);
    _lines(canvas, heights, columns, rows);
    if (config.showSummits) _summits(canvas, size, heights, columns, rows);
  }

  void _tint(Canvas canvas, Float32List h, int columns, int rows) {
    final n = columns * rows;
    final positions = Float32List(n * 2);
    final colors = Int32List(n);
    for (var k = 0; k < n; k++) {
      positions[k * 2] = (k % columns) * _cell;
      positions[k * 2 + 1] = (k ~/ columns) * _cell;
      colors[k] = Color.lerp(
        config.lowColor,
        config.highColor,
        ((h[k] - 0.12) / 0.62).clamp(0.0, 1.0),
      )!.toARGB32();
    }
    final indices = Uint16List((columns - 1) * (rows - 1) * 6);
    var o = 0;
    for (var j = 0; j < rows - 1; j++) {
      for (var i = 0; i < columns - 1; i++) {
        final a = j * columns + i;
        indices
          ..[o++] = a
          ..[o++] = a + 1
          ..[o++] = a + columns
          ..[o++] = a + 1
          ..[o++] = a + columns + 1
          ..[o++] = a + columns;
      }
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      colors: colors,
      indices: indices,
    );
    canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  /// Marching squares: each cell adds the piece of line that crosses it.
  void _lines(Canvas canvas, Float32List h, int columns, int rows) {
    final fine = <double>[];
    final bold = <double>[];
    final steps = math.max(2, config.levels);
    final crossing = Float32List(8);
    for (var j = 0; j < rows - 1; j++) {
      for (var i = 0; i < columns - 1; i++) {
        final k = j * columns + i;
        final a = h[k], b = h[k + 1];
        final c = h[k + columns + 1], d = h[k + columns];
        final low = math.min(math.min(a, b), math.min(c, d));
        final high = math.max(math.max(a, b), math.max(c, d));
        final x = i * _cell, y = j * _cell;
        for (
          var level = (low * steps).ceil();
          level <= (high * steps).floor();
          level++
        ) {
          final v = level / steps;
          var n = 0;
          void edge(
            double p,
            double q,
            double x0,
            double y0,
            double dx,
            double dy,
          ) {
            if ((p < v) == (q < v) || n > 6) return;
            final t = (v - p) / (q - p);
            crossing[n++] = x0 + dx * t * _cell;
            crossing[n++] = y0 + dy * t * _cell;
          }

          edge(a, b, x, y, 1, 0);
          edge(b, c, x + _cell, y, 0, 1);
          edge(d, c, x, y + _cell, 1, 0);
          edge(a, d, x, y, 0, 1);
          final out = level % 5 == 0 ? bold : fine;
          for (var m = 0; m + 3 < n; m += 4) {
            out
              ..add(crossing[m])
              ..add(crossing[m + 1])
              ..add(crossing[m + 2])
              ..add(crossing[m + 3]);
          }
        }
      }
    }
    for (final (points, width, alpha) in [
      (fine, 1.0, 0.62),
      (bold, 2.0, 1.0),
    ]) {
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.fromList(points),
        Paint()
          // Mixed, not transparent: overlapping ends would show as beads.
          ..color = Color.lerp(
            Color.lerp(config.lowColor, config.highColor, 0.5),
            config.lineColor,
            alpha,
          )!
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _summits(
    Canvas canvas,
    Size size,
    Float32List h,
    int columns,
    int rows,
  ) {
    const reach = 8;
    for (var j = reach; j < rows - reach; j++) {
      for (var i = reach; i < columns - reach; i++) {
        final v = h[j * columns + i];
        if (v < 0.6) continue;
        var top = true;
        for (var q = -reach; top && q <= reach; q++) {
          for (var p = -reach; top && p <= reach; p++) {
            final o = h[(j + q) * columns + i + p];
            if (o > v || (o == v && (q < 0 || q == 0 && p < 0))) top = false;
          }
        }
        if (!top) continue;
        // The true summit lies between grid points: fit a parabola each way.
        final k = j * columns + i;
        double fit(double before, double after) {
          final bend = before - 2 * v + after;
          return bend == 0
              ? 0
              : (0.5 * (before - after) / bend).clamp(-0.5, 0.5);
        }

        final at = Offset(
          (i + fit(h[k - 1], h[k + 1])) * _cell,
          (j + fit(h[k - columns], h[k + columns])) * _cell,
        );
        final edge = math.min(
          math.min(at.dx, size.width - at.dx),
          math.min(at.dy, size.height - at.dy),
        );
        // Fades in with height and near the frame, so marks never pop.
        final show =
            ((v - 0.62) / 0.09).clamp(0.0, 1.0) *
            ((edge - 44) / 16).clamp(0.0, 1.0);
        if (show == 0) continue;
        final color = config.lineColor.withValues(alpha: show);
        final mark = Path()
          ..moveTo(at.dx, at.dy - 5)
          ..lineTo(at.dx + 4.6, at.dy + 3.4)
          ..lineTo(at.dx - 4.6, at.dy + 3.4)
          ..close();
        canvas.drawPath(mark, Paint()..color = color);
        final label = TextPainter(
          text: TextSpan(
            text: '${(v * 1400).round()}',
            style: config.labelStyle.copyWith(
              color: (config.labelStyle.color ?? config.lineColor).withValues(
                alpha: show,
              ),
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label
          ..paint(canvas, at + Offset(8, -label.height / 2))
          ..dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_ContourPainter old) => old.config != config;
}
