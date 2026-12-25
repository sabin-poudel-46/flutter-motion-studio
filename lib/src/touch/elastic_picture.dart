import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Makes its child stretch like a rubber sheet.
///
/// Pull it anywhere: the sheet follows, folds catch the light, and it wobbles
/// back when let go. Its edges stay where they are.
class ElasticPicture extends StatefulWidget {
  /// Creates an elastic sheet.
  const ElasticPicture({
    super.key,
    required this.child,
    this.stiffness = 1,
    this.wobble = 0.6,
    this.shading = 0.6,
    this.reach = 0.26,
    this.onReleased,
  });

  /// The picture.
  final Widget child;

  /// Pull back towards the flat sheet. Higher is tighter.
  final double stiffness;

  /// How long it goes on wobbling, from 0 to 1.
  final double wobble;

  /// Strength of light and shade on the folds, from 0 to 1.
  final double shading;

  /// Size of the pinch as a fraction of the shorter side.
  final double reach;

  /// Called when a finger lets go.
  final VoidCallback? onReleased;

  @override
  State<ElasticPicture> createState() => _ElasticPictureState();
}

class _Grip {
  _Grip(this.from) : to = from;
  final Offset from;
  Offset to;
}

class _ElasticPictureState extends State<ElasticPicture>
    with MotionTickers, SceneClock {
  static const cells = 18, side = cells + 1, count = side * side;

  /// Displacement of every knot and its speed, in logical pixels.
  final Float32List _dx = Float32List(count), _dy = Float32List(count);
  final Float32List _vx = Float32List(count), _vy = Float32List(count);
  final Map<int, _Grip> _grips = {};
  Size _size = Size.zero;
  bool _stirred = false;

  @override
  bool get awake => _stirred || _grips.isNotEmpty;

  @override
  void advance(double dt) {
    // Small steps keep the springs from blowing up.
    const steps = 4;
    final h = dt / steps;
    final tension = 1500.0 * widget.stiffness;
    final home = 26.0 * widget.stiffness;
    final drag = 2.2 + 13 * (1 - widget.wobble.clamp(0.0, 1.0));
    for (var s = 0; s < steps; s++) {
      for (var y = 1; y < cells; y++) {
        for (var x = 1; x < cells; x++) {
          final i = y * side + x;
          final lx =
              (_dx[i - 1] + _dx[i + 1] + _dx[i - side] + _dx[i + side]) / 4 -
              _dx[i];
          final ly =
              (_dy[i - 1] + _dy[i + 1] + _dy[i - side] + _dy[i + side]) / 4 -
              _dy[i];
          _vx[i] += (lx * tension - _dx[i] * home - _vx[i] * drag) * h;
          _vy[i] += (ly * tension - _dy[i] * home - _vy[i] * drag) * h;
        }
      }
      for (var i = 0; i < count; i++) {
        _dx[i] += _vx[i] * h;
        _dy[i] += _vy[i] * h;
      }
      _hold(0.3);
    }
    var most = 0.0;
    for (var i = 0; i < count; i++) {
      most = math.max(
        most,
        _dx[i].abs() + _dy[i].abs() + (_vx[i].abs() + _vy[i].abs()) * 0.05,
      );
    }
    _stirred = most > 0.15;
    if (!_stirred && _grips.isEmpty) _flatten();
  }

  /// Drags the knots under each finger towards it.
  void _hold(double share) {
    if (_grips.isEmpty || _size.isEmpty) return;
    final reach = math.max(12, widget.reach * _size.shortestSide);
    for (final grip in _grips.values) {
      final pull = grip.to - grip.from;
      for (var y = 1; y < cells; y++) {
        for (var x = 1; x < cells; x++) {
          final i = y * side + x;
          final d2 =
              math.pow(x / cells * _size.width - grip.from.dx, 2) +
              math.pow(y / cells * _size.height - grip.from.dy, 2);
          final w = math.exp(-d2 / (reach * reach) * 2.2);
          if (w < 0.02) continue;
          final k = share * w;
          _dx[i] += (pull.dx * w - _dx[i]) * k;
          _dy[i] += (pull.dy * w - _dy[i]) * k;
          _vx[i] *= 1 - k;
          _vy[i] *= 1 - k;
        }
      }
    }
  }

  void _flatten() {
    for (final list in [_dx, _dy, _vx, _vy]) {
      list.fillRange(0, count, 0);
    }
    _stirred = false;
  }

  @override
  void settle() {
    _flatten();
    // A held picture still follows the finger, it just does not swing.
    _hold(1);
  }

  void _let(PointerEvent e) {
    if (_grips.remove(e.pointer) != null) {
      _stirred = true;
      widget.onReleased?.call();
    }
    wake();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) {
      _size = context.size ?? Size.zero;
      _grips[e.pointer] = _Grip(e.localPosition);
      wake();
    },
    onPointerMove: (e) {
      _grips[e.pointer]?.to = e.localPosition;
      if (still) wake();
    },
    onPointerUp: _let,
    onPointerCancel: _let,
    child: CapturedChild(
      painter: _SheetPainter(this, widget),
      child: widget.child,
    ),
  );
}

class _SheetPainter extends CapturePainter {
  _SheetPainter(this.sheet, this.config) : super(repaint: sheet.frame);
  final _ElasticPictureState sheet;
  final ElasticPicture config;

  static const _cells = _ElasticPictureState.cells;
  static const _side = _ElasticPictureState.side;

  /// Every cell is drawn as this many smaller ones along a smooth surface.
  static const _fine = 2, _n = _cells * _fine + 1;
  static final Uint16List _indices = _weave();

  static Uint16List _weave() {
    final list = Uint16List((_n - 1) * (_n - 1) * 6);
    var o = 0;
    for (var y = 0; y < _n - 1; y++) {
      for (var x = 0; x < _n - 1; x++) {
        final a = y * _n + x;
        list
          ..[o++] = a
          ..[o++] = a + 1
          ..[o++] = a + _n
          ..[o++] = a + 1
          ..[o++] = a + _n + 1
          ..[o++] = a + _n;
      }
    }
    return list;
  }

  @override
  bool get active => sheet._stirred || sheet._grips.isNotEmpty;

  double _smooth(Float32List from, double x, double y) {
    double pick(int x, int y) =>
        from[y.clamp(0, _cells) * _side + x.clamp(0, _cells)];
    final ix = math.min(x.floor(), _cells - 1);
    final iy = math.min(y.floor(), _cells - 1);
    final fx = x - ix, fy = y - iy;
    double curve(double a, double b, double c, double d, double t) =>
        b +
        0.5 *
            t *
            (c -
                a +
                t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));
    double row(int j) => curve(
      pick(ix - 1, j),
      pick(ix, j),
      pick(ix + 1, j),
      pick(ix + 2, j),
      fx,
    );
    return curve(row(iy - 1), row(iy), row(iy + 1), row(iy + 2), fy);
  }

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final points = Float32List(_n * _n * 2), source = Float32List(_n * _n * 2);
    final shade = Int32List(_n * _n), light = Int32List(_n * _n);
    final height = Float32List(_n * _n);
    final cw = size.width / _cells, ch = size.height / _cells;
    for (var j = 0; j < _n; j++) {
      for (var i = 0; i < _n; i++) {
        final v = j * _n + i;
        final x = i / _fine, y = j / _fine;
        points[v * 2] = x * cw + _smooth(sheet._dx, x, y);
        points[v * 2 + 1] = y * ch + _smooth(sheet._dy, x, y);
        height[v] = math.sqrt(
          math.pow(points[v * 2] - x * cw, 2) +
              math.pow(points[v * 2 + 1] - y * ch, 2),
        );
        source[v * 2] = x * cw * pixelRatio;
        source[v * 2 + 1] = y * ch * pixelRatio;
      }
    }
    for (var j = 0; j < _n; j++) {
      for (var i = 0; i < _n; i++) {
        final v = j * _n + i;
        final l = j * _n + math.max<int>(0, i - 1);
        final r = j * _n + math.min<int>(_n - 1, i + 1);
        final u = math.max(0, j - 1) * _n + i;
        final d = math.min(_n - 1, j + 1) * _n + i;
        // A pulled spot stands proud, so its slopes face the light or turn away.
        final slope =
            (height[r] - height[l]) / (cw * 2 / _fine) * 0.6 +
            (height[d] - height[u]) / (ch * 2 / _fine) * 0.8;
        final lit = (slope * config.shading).clamp(-1.0, 1.0);
        final dark = (255 * (1 + math.min(0.0, lit) * 0.62)).round();
        shade[v] = 0xFF000000 | dark << 16 | dark << 8 | dark;
        light[v] = (math.max(0.0, lit) * 105).round() << 24 | 0xFFFFFF;
      }
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      points,
      textureCoordinates: source,
      colors: shade,
      indices: _indices,
    );
    final glints = ui.Vertices.raw(
      VertexMode.triangles,
      points,
      colors: light,
      indices: _indices,
    );
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawVertices(
        mesh,
        BlendMode.modulate,
        Paint()
          ..shader = ui.ImageShader(
            image,
            TileMode.clamp,
            TileMode.clamp,
            Matrix4.identity().storage,
            filterQuality: FilterQuality.medium,
          ),
      )
      ..drawVertices(glints, BlendMode.dst, Paint())
      ..restore();
    mesh.dispose();
    glints.dispose();
  }
}
