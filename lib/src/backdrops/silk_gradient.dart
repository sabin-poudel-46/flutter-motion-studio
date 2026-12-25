import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// A field of colour that moves like cloth in slow water.
///
/// Colours are pinned to a loose grid whose knots drift, so they stretch and
/// fold into each other instead of sliding past as separate blobs. Changing
/// [colors] dyes the cloth gradually. A finger pulls at it.
class SilkGradient extends StatefulWidget {
  /// Creates a gradient behind [child].
  const SilkGradient({
    super.key,
    this.columns = 3,
    this.colors = const [
      Color(0xFF20314F),
      Color(0xFF3E5C76),
      Color(0xFFF2A65A),
      Color(0xFF7A2E4D),
      Color(0xFFE4572E),
      Color(0xFFF7D08A),
      Color(0xFF2A1A3E),
      Color(0xFF9C2F4F),
      Color(0xFFF08A4B),
    ],
    this.drift = 0.6,
    this.speed = 1,
    this.sheen = 0.5,
    this.dyeDuration = const Duration(milliseconds: 1400),
    this.child,
  }) : assert(columns >= 2, 'a grid needs two columns');

  /// Colours per row.
  final int columns;

  /// Colours row by row. The length must be a multiple of [columns], with at
  /// least two rows.
  final List<Color> colors;

  /// How far knots wander, from 0 to 1.
  final double drift;

  /// Speed of the movement.
  final double speed;

  /// Strength of the light on the folds, from 0 to 1.
  final double sheen;

  /// Time to take on new [colors].
  final Duration dyeDuration;

  /// Content over the gradient.
  final Widget? child;

  @override
  State<SilkGradient> createState() => _SilkGradientState();
}

class _SilkGradientState extends State<SilkGradient>
    with MotionTickers, SceneClock {
  late List<Color> _from = widget.colors;
  double _dye = 1;
  double _age = 3;
  Offset? _finger;
  Offset _pull = Offset.zero;
  double _grip = 0;

  @override
  bool get awake =>
      widget.speed * widget.drift > 0 ||
      _dye < 1 ||
      _finger != null ||
      _grip > 0.002;

  List<Color> get _now => [
    for (var i = 0; i < widget.colors.length; i++)
      Color.lerp(
        i < _from.length ? _from[i] : widget.colors[i],
        widget.colors[i],
        Curves.easeInOut.transform(_dye),
      )!,
  ];

  @override
  void didUpdateWidget(SilkGradient oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.columns != widget.columns) {
      _from = widget.colors;
    } else if (!_same(oldWidget.colors, widget.colors)) {
      final dye = Curves.easeInOut.transform(_dye);
      _from = [
        for (var i = 0; i < oldWidget.colors.length; i++)
          Color.lerp(
            i < _from.length ? _from[i] : oldWidget.colors[i],
            oldWidget.colors[i],
            dye,
          )!,
      ];
      _dye = 0;
    }
    wake();
  }

  static bool _same(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void advance(double dt) {
    _age += dt * widget.speed;
    final dye = widget.dyeDuration.inMicroseconds / 1e6;
    _dye = dye <= 0 ? 1 : math.min(1, _dye + dt / dye);
    final finger = _finger;
    if (finger != null) _pull += (finger - _pull) * math.min(1, dt * 9);
    _grip += ((finger == null ? 0 : 1) - _grip) * math.min(1, dt * 4);
  }

  @override
  void settle() => _dye = 1;

  void _hold(Offset? at) {
    if (at != null && _finger == null && _grip < 0.05) _pull = at;
    _finger = still ? null : at;
    wake();
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.colors.length % widget.columns == 0 &&
          widget.colors.length >= widget.columns * 2,
      'colors must fill at least two whole rows',
    );
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _hold(e.localPosition),
      onPointerMove: (e) => _hold(e.localPosition),
      onPointerUp: (_) => _hold(null),
      onPointerCancel: (_) => _hold(null),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: RepaintBoundary(
              child: CustomPaint(painter: _SilkPainter(this, widget, frame)),
            ),
          ),
          ?widget.child,
        ],
      ),
    );
  }
}

class _SilkPainter extends CustomPainter {
  _SilkPainter(this.silk, this.config, Listenable frame)
    : super(repaint: frame);
  final _SilkGradientState silk;
  final SilkGradient config;

  static const _fine = 26;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final colors = silk._now;
    final columns = config.columns, rows = colors.length ~/ columns;
    final t = silk._age;
    // Knots. Those on the rim slide along it, so the cloth always covers.
    final kx = Float64List(colors.length), ky = Float64List(colors.length);
    for (var i = 0; i < colors.length; i++) {
      final c = i % columns, r = i ~/ columns;
      final wide = config.drift * 0.36 / (columns - 1);
      final tall = config.drift * 0.36 / (rows - 1);
      final edgeX = c == 0 || c == columns - 1;
      final edgeY = r == 0 || r == rows - 1;
      kx[i] =
          c / (columns - 1) +
          (edgeX ? 0 : wide * 1.6) *
              (math.sin(t * 0.43 + i * 2.1) + 0.5 * math.sin(t * 0.71 + i));
      ky[i] =
          r / (rows - 1) +
          (edgeY ? 0 : tall * 1.6) *
              (math.cos(t * 0.37 + i * 1.7) + 0.5 * math.cos(t * 0.59 + i * 3));
    }
    const n = (_fine + 1) * (_fine + 1);
    final positions = Float32List(n * 2);
    final tints = Int32List(n);
    final grip = silk._grip;
    for (var j = 0; j <= _fine; j++) {
      for (var i = 0; i <= _fine; i++) {
        final u = i / _fine * (columns - 1), v = j / _fine * (rows - 1);
        final c = math.min(u.floor(), columns - 2);
        final r = math.min(v.floor(), rows - 2);
        final fu = u - c, fv = v - r;
        // Eased weights: no visible seams where cells meet.
        final su = fu * fu * (3 - 2 * fu), sv = fv * fv * (3 - 2 * fv);
        final a = r * columns + c, b = a + 1, d = a + columns, e = d + 1;
        double mix(double p, double q, double s, double w) =>
            (p + (q - p) * fu) * (1 - fv) + (s + (w - s) * fu) * fv;
        double tone(double p, double q, double s, double w) =>
            (p + (q - p) * su) * (1 - sv) + (s + (w - s) * su) * sv;
        var x = mix(kx[a], kx[b], kx[d], kx[e]);
        var y = mix(ky[a], ky[b], ky[d], ky[e]);
        // Folds: a travelling wave that both bends the cloth and lights it.
        final wave =
            math.sin(x * 5.2 + y * 3.1 + t * 0.6) +
            0.6 * math.sin(x * -3.7 + y * 6.3 - t * 0.45);
        x = x * size.width;
        y = y * size.height;
        if (grip > 0) {
          final dx = silk._pull.dx - x, dy = silk._pull.dy - y;
          final near = math.exp(
            -(dx * dx + dy * dy) /
                (size.shortestSide * size.shortestSide * 0.07),
          );
          final rim = i == 0 || j == 0 || i == _fine || j == _fine ? 0 : 1;
          x += dx * near * 0.55 * grip * rim;
          y += dy * near * 0.55 * grip * rim;
        }
        final k = j * (_fine + 1) + i;
        positions[k * 2] = x;
        positions[k * 2 + 1] = y;
        final light = wave * 0.07 * config.sheen;
        int channel(double Function(Color c) of) {
          final m = tone(
            of(colors[a]) * of(colors[a]),
            of(colors[b]) * of(colors[b]),
            of(colors[d]) * of(colors[d]),
            of(colors[e]) * of(colors[e]),
          );
          // Mixed as light, which keeps the middle of a blend from greying.
          return ((math.sqrt(m) + light).clamp(0.0, 1.0) * 255).round();
        }

        tints[k] =
            0xFF000000 |
            channel((c) => c.r) << 16 |
            channel((c) => c.g) << 8 |
            channel((c) => c.b);
      }
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      colors: tints,
      indices: _indices,
    );
    canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  static final Uint16List _indices = () {
    final out = Uint16List(_fine * _fine * 6);
    var o = 0;
    for (var j = 0; j < _fine; j++) {
      for (var i = 0; i < _fine; i++) {
        final a = j * (_fine + 1) + i, d = a + _fine + 1;
        // Diagonals alternate, so no direction stands out.
        final flip = (i + j).isEven;
        for (final k
            in flip
                ? [a, a + 1, d, a + 1, d + 1, d]
                : [a, a + 1, d + 1, a, d + 1, d]) {
          out[o++] = k;
        }
      }
    }
    return out;
  }();

  @override
  bool shouldRepaint(_SilkPainter old) => old.config != config;
}
