import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// Pattern that a [TurningTiles] wall settles into.
enum TilePattern {
  /// Every band closes into a circle.
  circles,

  /// Bands run across in waves.
  waves,

  /// Each tile chooses for itself.
  maze,
}

/// A wall of tiles that rewires its own ribbons.
///
/// Every tile carries two quarter bends. Turning a tile by a right angle joins
/// different neighbours, so the same tiles make circles, waves or a maze. Turns
/// spread out from the last touch.
class TurningTiles extends StatefulWidget {
  /// Creates a wall that fills its box.
  const TurningTiles({
    super.key,
    this.pattern = TilePattern.circles,
    this.columns = 5,
    this.colors = const [
      Color(0xFF17305C),
      Color(0xFFE5502B),
      Color(0xFFF6EBD3),
    ],
    this.backgroundColor = const Color(0xFFF2B53C),
    this.stagger = const Duration(milliseconds: 110),
    this.turnDuration = const Duration(milliseconds: 620),
    this.seed = 2,
    this.onTap,
  });

  /// The pattern to turn into.
  final TilePattern pattern;

  /// Tiles across the shorter side.
  final int columns;

  /// Stripes of a ribbon from its edge to its middle.
  final List<Color> colors;

  /// Colour between the ribbons.
  final Color backgroundColor;

  /// Delay for each tile further from the touch.
  final Duration stagger;

  /// Time for one tile to turn.
  final Duration turnDuration;

  /// Chooses the maze.
  final int seed;

  /// Called on a tap. The next change of [pattern] spreads from there.
  final VoidCallback? onTap;

  @override
  State<TurningTiles> createState() => _TurningTilesState();
}

class _TurningTilesState extends State<TurningTiles>
    with MotionTickers, SceneClock {
  int _across = 0, _down = 0;
  double _side = 1;
  Size _size = Size.zero;

  /// Quarter turns so far, per tile, and where the current turn began.
  List<int> _goal = [];
  List<double> _from = [];
  List<double> _delay = [];
  double _since = 1e9;
  Offset? _origin;

  double get _turn => math.max(0.001, widget.turnDuration.inMicroseconds / 1e6);

  @override
  bool get awake =>
      _delay.isNotEmpty && _since < _delay.reduce(math.max) + _turn;

  void _layOut(Size size) {
    if (size == _size && _across > 0) return;
    _size = size;
    _side = size.shortestSide / math.max(1, widget.columns);
    _across = (size.width / _side).ceil();
    _down = (size.height / _side).ceil();
    final n = _across * _down;
    _goal = [for (var i = 0; i < n; i++) _wanted(i)];
    _from = [for (final g in _goal) g.toDouble()];
    _delay = List.filled(n, 0);
    _since = 1e9;
  }

  /// 0 or 1: which pair of corners the bends of tile [i] sit in.
  int _wanted(int i) {
    final x = i % _across, y = i ~/ _across;
    return switch (widget.pattern) {
      TilePattern.circles => (x + y) % 2,
      TilePattern.waves => x % 2,
      TilePattern.maze => math.Random(widget.seed * 7919 + i * 31).nextInt(2),
    };
  }

  @override
  void didUpdateWidget(TurningTiles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.columns != widget.columns) {
      _across = 0;
    } else if (oldWidget.pattern != widget.pattern ||
        oldWidget.seed != widget.seed) {
      _spread();
    }
  }

  double _angle(int i) {
    final t = ((_since - _delay[i]) / _turn).clamp(0.0, 1.0);
    // Leaves gently, overshoots a little and clicks in.
    final e = t < 1 ? const Cubic(0.5, 0, 0.18, 1.22).transform(t) : 1.0;
    return _from[i] + (_goal[i] - _from[i]) * e;
  }

  void _spread() {
    if (_across == 0) return;
    final centre = _origin ?? _size.center(Offset.zero);
    final step = widget.stagger.inMicroseconds / 1e6;
    final next = [for (var i = 0; i < _goal.length; i++) _angle(i)];
    for (var i = 0; i < _goal.length; i++) {
      final at = Offset((i % _across + 0.5), (i ~/ _across + 0.5)) * _side;
      _from[i] = next[i];
      _delay[i] = (at - centre).distance / _side * step;
      // Always onwards, never back, so repeated changes keep rolling.
      if (_goal[i] % 2 != _wanted(i)) _goal[i]++;
    }
    _since = 0;
    _origin = null;
    wake();
  }

  @override
  void advance(double dt) => _since += dt;

  @override
  void settle() {
    _since = 1e9;
    _from = [for (final g in _goal) g.toDouble()];
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    label: widget.onTap == null ? null : 'Tile pattern',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: widget.onTap == null
          ? null
          : (d) {
              _origin = d.localPosition;
              widget.onTap!();
            },
      child: LayoutBuilder(
        builder: (context, box) {
          _layOut(box.biggest);
          return RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _TilePainter(this, widget),
            ),
          );
        },
      ),
    ),
  );
}

class _TilePainter extends CustomPainter {
  _TilePainter(this.wall, this.config) : super(repaint: wall.frame);
  final _TurningTilesState wall;
  final TurningTiles config;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(config.backgroundColor, BlendMode.src);
    final s = wall._side;
    final n = config.colors.length;
    final band = s * 0.56;
    final tile = Rect.fromCenter(center: Offset.zero, width: s, height: s);
    final brushes = [
      for (final (i, c) in config.colors.indexed)
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band * (1 - i / n)
          ..color = c,
    ];
    final ground = Paint()..color = config.backgroundColor;
    // Tiles in motion are drawn last, over their neighbours.
    for (final moving in const [false, true]) {
      for (var i = 0; i < wall._goal.length; i++) {
        final angle = wall._angle(i);
        final off = (angle - angle.roundToDouble()).abs();
        if ((off > 0.0005) != moving) continue;
        canvas
          ..save()
          ..translate(
            (i % wall._across + 0.5) * s,
            (i ~/ wall._across + 0.5) * s,
          );
        if (moving) {
          // Shrinks just enough for its corners to clear the tiles around it.
          final a = off * math.pi / 2;
          canvas
            ..scale(1 / (math.cos(a) + math.sin(a)))
            ..rotate(angle * math.pi / 2);
        } else {
          canvas.rotate(angle.round() % 2 * math.pi / 2);
        }
        // Resting tiles are cut hard: where two soft edges meet, every layer of
        // the ribbon underneath would show as a hairline.
        canvas.clipRect(tile, doAntiAlias: moving);
        if (moving) canvas.drawRect(tile, ground);
        for (final brush in brushes) {
          canvas
            ..drawCircle(tile.topLeft, s / 2, brush)
            ..drawCircle(tile.bottomRight, s / 2, brush);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_TilePainter old) => true;
}
