import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../core/noise.dart';

/// A stone that the lines of a [FlowLines] drawing part around.
class FlowStone {
  /// Creates a stone.
  const FlowStone(this.center, this.radius, this.color);

  /// Position as fractions of the width and height.
  final Offset center;

  /// Radius as a fraction of the shorter side.
  final double radius;

  /// Fill.
  final Color color;
}

/// A line drawing of a current parting around stones.
///
/// Lines keep an even distance from each other and grow from one edge to the
/// other. A new [seed] draws the current again with different bends. At rest
/// nothing runs.
class FlowLines extends StatefulWidget {
  /// Creates a drawing that fills its box.
  const FlowLines({
    super.key,
    this.seed = 3,
    this.stones = const [
      FlowStone(Offset(0.63, 0.36), 0.21, Color(0xFFD9431E)),
      FlowStone(Offset(0.27, 0.71), 0.105, Color(0xFFE9A93A)),
    ],
    this.spacing = 7,
    this.turbulence = 0.6,
    this.lineColor = const Color(0xFF1D2B4F),
    this.accentColor = const Color(0xFFD9431E),
    this.backgroundColor = const Color(0xFFF1ECE0),
    this.duration = const Duration(milliseconds: 2600),
  });

  /// Chooses the bends.
  final int seed;

  /// What the lines flow around.
  final List<FlowStone> stones;

  /// Distance between lines in logical pixels. Work grows with its square.
  final double spacing;

  /// How far the current strays from a straight course, from 0 to 1.
  final double turbulence;

  /// Colour of the lines.
  final Color lineColor;

  /// Colour of the few lines that stand out.
  final Color accentColor;

  /// Paper colour.
  final Color backgroundColor;

  /// Time to draw everything.
  final Duration duration;

  @override
  State<FlowLines> createState() => _FlowLinesState();
}

class _FlowLinesState extends State<FlowLines>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  Size _size = Size.zero;
  _Drawing? _now;
  _Drawing? _old;

  @override
  void initState() {
    super.initState();
    _draw.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _old?.dispose();
        _old = null;
      }
    });
  }

  void _layOut(Size size) {
    if (size == _size) return;
    final first = _size.isEmpty;
    _size = size;
    _renew(keep: false);
    if (first) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Motion.play(context, _draw);
      });
    }
  }

  void _renew({required bool keep}) {
    _old?.dispose();
    _old = null;
    if (keep) {
      _old = _now;
    } else {
      _now?.dispose();
    }
    _now = _size.isEmpty ? null : _Drawing(widget, _size);
  }

  @override
  void didUpdateWidget(FlowLines oldWidget) {
    super.didUpdateWidget(oldWidget);
    _draw.duration = widget.duration;
    final redraw =
        oldWidget.seed != widget.seed ||
        oldWidget.spacing != widget.spacing ||
        oldWidget.turbulence != widget.turbulence ||
        oldWidget.stones != widget.stones;
    if (redraw) {
      _renew(keep: oldWidget.stones == widget.stones);
      Motion.play(context, _draw);
    } else {
      _now?.restyle(widget);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _now?.dispose();
    _old?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) {
        _layOut(box.biggest);
        return RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _FlowPainter(_draw, widget, _now, _old),
          ),
        );
      },
    ),
  );
}

/// One traced line: positions, half widths and when it starts.
class _Line {
  _Line(this.points, this.widths, this.start, this.accent);
  final List<Offset> points;
  final List<double> widths;
  final double start;
  final bool accent;

  /// The stretch between two indices as a filled, tapering shape.
  Path outline(int from, int to) {
    final path = Path();
    final n = to - from;
    if (n < 2) return path;
    final left = Float32List((n + 1) * 2);
    final right = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final k = from + i;
      final a = points[math.max(0, k - 1)];
      final b = points[math.min(points.length - 1, k + 1)];
      final d = b - a;
      final l = d.distance;
      // The pen lifts off over the last few steps at either end.
      final lift = math.min(1.0, math.min(i, n - i) / 7);
      final w = widths[k] * lift;
      final normal = l == 0 ? Offset.zero : Offset(-d.dy, d.dx) / l * w;
      final p = points[k];
      left[i * 2] = p.dx + normal.dx;
      left[i * 2 + 1] = p.dy + normal.dy;
      right.add(p - normal);
    }
    path.moveTo(left[0], left[1]);
    for (var i = 1; i <= n; i++) {
      path.lineTo(left[i * 2], left[i * 2 + 1]);
    }
    for (final p in right.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }
}

class _Drawing {
  _Drawing(FlowLines config, this.size) {
    _trace(config);
    restyle(config);
  }

  final Size size;
  final List<_Line> lines = [];
  ui.Picture? _finished;

  static const _step = 3.0;

  void _trace(FlowLines config) {
    final noise = SmoothNoise(config.seed);
    final random = math.Random(config.seed);
    final gap = math.max(3.0, config.spacing);
    final short = size.shortestSide;
    final margin = gap * 2;
    final lean = (random.nextDouble() - 0.5) * 0.5;
    final stones = [
      for (final s in config.stones)
        (
          Offset(s.center.dx * size.width, s.center.dy * size.height),
          s.radius * short + gap * 0.9,
        ),
    ];

    // Past a round stone the direction of the water is known exactly: it is a
    // uniform stream plus a dipole. Noise then bends the whole thing.
    Offset flow(Offset p) {
      final n =
          noise.at(p.dx / short * 1.5, p.dy / short * 1.5) +
          0.35 * noise.at(p.dx / short * 3.6 + 9, p.dy / short * 3.6);
      var calm = 1.0;
      for (final (c, r) in stones) {
        calm *= (((p - c).distance - r) / (r * 1.3)).clamp(0.0, 1.0);
      }
      final angle = lean + n * 2.4 * config.turbulence * calm;
      final ux = math.cos(angle), uy = math.sin(angle);
      var vx = ux, vy = uy;
      for (final (c, r) in stones) {
        final x = p.dx - c.dx, y = p.dy - c.dy;
        final d2 = math.max(x * x + y * y, 1.0);
        final k = r * r / d2;
        final along = 2 * (ux * x + uy * y) / d2;
        vx += k * (ux - along * x);
        vy += k * (uy - along * y);
      }
      final l = math.sqrt(vx * vx + vy * vy);
      return l < 1e-4 ? Offset(ux, uy) : Offset(vx / l, vy / l);
    }

    // Points already on paper, bucketed so that only neighbours are compared.
    final columns = ((size.width + margin * 2) / gap).ceil() + 1;
    final rows = ((size.height + margin * 2) / gap).ceil() + 1;
    final cells = List<List<Offset>?>.filled(columns * rows, null);
    int column(double x) =>
        ((x + margin) / gap).floor().clamp(0, columns - 1).toInt();
    int row(double y) =>
        ((y + margin) / gap).floor().clamp(0, rows - 1).toInt();
    double nearest(Offset p) {
      var best = gap * gap * 4;
      final cx = column(p.dx), cy = row(p.dy);
      for (var j = math.max(0, cy - 1); j <= math.min(rows - 1, cy + 1); j++) {
        for (
          var i = math.max(0, cx - 1);
          i <= math.min(columns - 1, cx + 1);
          i++
        ) {
          final cell = cells[j * columns + i];
          if (cell == null) continue;
          for (final q in cell) {
            final d = (p - q).distanceSquared;
            if (d < best) best = d;
          }
        }
      }
      return math.sqrt(best);
    }

    bool open(Offset p) =>
        p.dx > -margin &&
        p.dy > -margin &&
        p.dx < size.width + margin &&
        p.dy < size.height + margin &&
        stones.every((s) => (p - s.$1).distance > s.$2 - gap * 0.2);

    List<Offset> walk(Offset from, double sign) {
      final out = <Offset>[];
      var p = from;
      for (var i = 0; i < 700; i++) {
        final half = p + flow(p) * (_step * sign / 2);
        p += flow(half) * (_step * sign);
        if (!open(p) || nearest(p) < gap * 0.52) break;
        out.add(p);
      }
      return out;
    }

    final queue = <Offset>[
      Offset(size.width * 0.5, size.height * 0.5),
      for (var i = 0; i < 12; i++) Offset(0, size.height * i / 11),
    ];
    // Seeds next to finished lines come first, which is what keeps the
    // distance even: Jobard and Lefer, 1997.
    for (var next = 0; next < queue.length && lines.length < 1200; next++) {
      final seed = queue[next];
      if (!open(seed) || nearest(seed) < gap * 0.98) continue;
      final points = [...walk(seed, -1).reversed, seed, ...walk(seed, 1)];
      if (points.length < 12) continue;
      final accent = random.nextDouble() < 0.045 && points.length > 60;
      final swell = random.nextDouble() * 9;
      lines.add(
        _Line(
          points,
          [
            for (var i = 0; i < points.length; i++)
              // Thinner where lines crowd together, as a careful hand would.
              gap *
                  (accent ? 0.3 : 0.17) *
                  (0.72 + 0.4 * noise.at(i * 0.035 + swell, swell)) *
                  (((nearest(points[i]) / gap) - 0.35) / 0.6).clamp(0.35, 1.0),
          ],
          points.first.dx / size.width * 0.38 + random.nextDouble() * 0.2,
          accent,
        ),
      );
      for (final (i, p) in points.indexed) {
        (cells[row(p.dy) * columns + column(p.dx)] ??= []).add(p);
        if (i % 4 == 0) {
          final f = flow(p);
          final side = Offset(-f.dy, f.dx) * gap;
          queue
            ..add(p + side)
            ..add(p - side);
        }
      }
    }
  }

  late Color _ink, _accent;

  void restyle(FlowLines config) {
    _ink = config.lineColor;
    _accent = config.accentColor;
    _finished?.dispose();
    _finished = null;
  }

  void paint(Canvas canvas, double t, {required bool leaving}) {
    if (!leaving && t >= 1) {
      canvas.drawPicture(_finished ??= _record());
      return;
    }
    final ink = Path();
    final accent = Path();
    for (final line in lines) {
      final start = line.start.clamp(0.0, 0.6);
      final k = Curves.easeInOutSine.transform(
        ((t * (leaving ? 1.9 : 1) - start) / 0.4).clamp(0.0, 1.0),
      );
      final last = line.points.length - 1;
      final cut = (last * k).round();
      if (leaving ? cut >= last : cut < 2) continue;
      (line.accent ? accent : ink).addPath(
        leaving ? line.outline(cut, last) : line.outline(0, cut),
        Offset.zero,
      );
    }
    canvas
      ..drawPath(ink, Paint()..color = _ink)
      ..drawPath(accent, Paint()..color = _accent);
  }

  ui.Picture _record() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final accent in const [false, true]) {
      final path = Path();
      for (final line in lines) {
        if (line.accent != accent) continue;
        path.addPath(line.outline(0, line.points.length - 1), Offset.zero);
      }
      canvas.drawPath(path, Paint()..color = accent ? _accent : _ink);
    }
    return recorder.endRecording();
  }

  void dispose() => _finished?.dispose();
}

class _FlowPainter extends CustomPainter {
  _FlowPainter(this.draw, this.config, this.now, this.old)
    : super(repaint: draw);

  final Animation<double> draw;
  final FlowLines config;
  final _Drawing? now;
  final _Drawing? old;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(config.backgroundColor, BlendMode.src);
    final t = draw.value;
    if (t < 1) old?.paint(canvas, t, leaving: true);
    // Follows the old lines out instead of drawing across them.
    final fresh = old == null ? t : ((t - 0.18) / 0.82).clamp(0.0, 1.0);
    now?.paint(canvas, fresh, leaving: false);
    for (final (i, s) in config.stones.indexed) {
      final grow = old != null
          ? 1.0
          : MotionCurves.enter.transform(((t - i * 0.08) / 0.4).clamp(0, 1));
      canvas.drawCircle(
        Offset(s.center.dx * size.width, s.center.dy * size.height),
        s.radius * size.shortestSide * grow,
        Paint()..color = s.color,
      );
    }
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.config != config || old.now != now || old.old != this.old;
}
