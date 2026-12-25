import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/particles.dart';

/// Paints with light, like a torch in front of an open camera.
///
/// Every finger leaves its own glowing ribbon, thin where it was fast and full
/// where it lingered. Ribbons cool down and fade.
class LightPainting extends StatefulWidget {
  /// Creates a dark sheet to paint on.
  const LightPainting({
    super.key,
    this.colors = const [
      Color(0xFFFF5D73),
      Color(0xFFFFB347),
      Color(0xFF4FD6C2),
      Color(0xFF7B8CFF),
    ],
    this.width = 15,
    this.life = const Duration(milliseconds: 3600),
    this.sparks = true,
    this.onStroke,
    this.child,
  });

  /// Colours, one after another along a ribbon.
  final List<Color> colors;

  /// Width of a slow ribbon.
  final double width;

  /// Time a point of light takes to fade.
  final Duration life;

  /// Whether sparks fall off the light.
  final bool sparks;

  /// Called when a finger is lifted.
  final VoidCallback? onStroke;

  /// Shown underneath.
  final Widget? child;

  @override
  State<LightPainting> createState() => _LightPaintingState();
}

class _Dab {
  _Dab(this.at, this.width, this.along);
  final Offset at;
  final double width;

  /// Distance travelled, which picks the colour.
  final double along;
  double age = 0;
}

class _Ribbon {
  _Ribbon(this.shift);
  final double shift;
  final List<_Dab> dabs = [];

  /// The last reported position. The curve ends half way before it.
  Offset tip = Offset.zero;
}

class _LightPaintingState extends State<LightPainting>
    with MotionTickers, SceneClock {
  final Map<int, _Ribbon> _open = {};
  final List<_Ribbon> _ribbons = [];
  final ParticlePool _sparks = ParticlePool(180);
  final Float32List _heat = Float32List(180);
  final math.Random _random = math.Random(9);
  int _next = 0;
  double _shift = 0;

  double get _life => math.max(0.2, widget.life.inMilliseconds / 1000);

  @override
  bool get awake => _ribbons.isNotEmpty || _heat.any((h) => h > 0);

  @override
  void advance(double dt) {
    for (final r in _ribbons) {
      for (final d in r.dabs) {
        d.age += dt;
      }
    }
    // The last dab of an open ribbon stays: the finger is still there.
    for (final r in _ribbons) {
      final held = _open.containsValue(r);
      if (held && r.dabs.isNotEmpty) r.dabs.last.age = 0;
      r.dabs.removeWhere((d) => d.age > _life);
    }
    _ribbons.removeWhere((r) => r.dabs.isEmpty);
    for (var i = 0; i < _heat.length; i++) {
      if (_heat[i] <= 0) continue;
      _heat[i] = math.max(0, _heat[i] - dt * 0.9);
      _sparks.vy[i] += 90 * dt;
      _sparks.vx[i] *= 1 - 1.2 * dt;
      _sparks.x[i] += _sparks.vx[i] * dt;
      _sparks.y[i] += _sparks.vy[i] * dt;
    }
  }

  // Without motion the painting stays until the next stroke begins.
  @override
  void settle() {
    if (_ribbons.length > 1 && _open.isNotEmpty) {
      _ribbons.removeWhere((r) => !_open.containsValue(r));
    }
  }

  Color _tone(double along) {
    final s = along / 130 % widget.colors.length;
    final i = s.floor() % widget.colors.length;
    return Color.lerp(
      widget.colors[i],
      widget.colors[(i + 1) % widget.colors.length],
      s - s.floor(),
    )!;
  }

  void _down(PointerDownEvent e) {
    final ribbon = _Ribbon(_shift)..tip = e.localPosition;
    _shift += 170;
    ribbon.dabs.add(_Dab(e.localPosition, widget.width, 0));
    _open[e.pointer] = ribbon;
    _ribbons.add(ribbon);
    wake();
  }

  /// Curves from the end of [ribbon] past its tip to [to].
  void _extend(_Ribbon ribbon, Offset to) {
    if (ribbon.dabs.isEmpty) {
      ribbon.dabs.add(_Dab(ribbon.tip, widget.width, 0));
    }
    final last = ribbon.dabs.last;
    final bend = ribbon.tip;
    final step = (bend - last.at).distance + (to - bend).distance;
    // Light spread over a longer way is thinner. Eased, so that no step shows.
    final goal = widget.width * (0.35 + 0.65 / (1 + step / 16));
    final width = last.width + (goal - last.width) * 0.18;
    // Fast fingers report few points, so the gaps are filled in.
    final parts = math.max(1, (step / 6).ceil());
    for (var i = 1; i <= parts; i++) {
      final t = i / parts, s = 1 - t;
      ribbon.dabs.add(
        _Dab(
          last.at * (s * s) + bend * (2 * s * t) + to * (t * t),
          last.width + (width - last.width) * t,
          last.along + step * t,
        ),
      );
    }
  }

  void _move(PointerMoveEvent e) {
    final ribbon = _open[e.pointer];
    if (ribbon == null || (e.localPosition - ribbon.tip).distance < 3) return;
    // Corners at the middle between two reports join without a kink.
    _extend(ribbon, Offset.lerp(ribbon.tip, e.localPosition, 0.5)!);
    ribbon.tip = e.localPosition;
    final last = ribbon.dabs.last;
    if (widget.sparks && !still && _random.nextDouble() < 0.7) {
      final i = _next = (_next + 1) % _heat.length;
      final a = _random.nextDouble() * math.pi * 2;
      final v = 12 + 46 * _random.nextDouble();
      _heat[i] = 0.5 + 0.5 * _random.nextDouble();
      _sparks
        ..x[i] = e.localPosition.dx
        ..y[i] = e.localPosition.dy
        ..vx[i] = math.cos(a) * v + e.delta.dx * 3
        ..vy[i] = math.sin(a) * v + e.delta.dy * 3
        ..color[i] = Color.lerp(
          _tone(last.along + ribbon.shift),
          const Color(0xFFFFFFFF),
          0.5,
        )!.toARGB32();
    }
    wake();
  }

  void _up(PointerEvent e) {
    final ribbon = _open.remove(e.pointer);
    if (ribbon != null) {
      _extend(ribbon, ribbon.tip);
      widget.onStroke?.call();
    }
    wake();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: _LightPainter(this, widget, frame),
        child: widget.child ?? const SizedBox.expand(),
      ),
    ),
  );
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.light, this.config, Listenable frame)
    : super(repaint: frame);
  final _LightPaintingState light;
  final LightPainting config;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final r in light._ribbons) {
      if (r.dabs.length < 2) {
        for (final d in r.dabs) {
          final tone = light._tone(d.along + r.shift);
          canvas.drawCircle(
            d.at,
            d.width * 1.6,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.radial(
                d.at,
                d.width * 1.6,
                [const Color(0xFFFFFFFF), tone, tone.withValues(alpha: 0)],
                const [0.1, 0.3, 1],
              ),
          );
        }
        continue;
      }
      // Halo, colour and white heart, each fading out sideways in the mesh.
      _strip(canvas, r, 3.4, 0.24, 0);
      _strip(canvas, r, 1.15, 0.85, 0.12);
      _strip(canvas, r, 0.42, 1, 0.9);
    }
    final sparks = light._sparks;
    for (var i = 0; i < light._heat.length; i++) {
      final h = light._heat[i];
      sparks
        ..alpha[i] = math.min(1, h * 1.6)
        ..size[i] = 2 + 5 * h;
    }
    sparks.draw(canvas, shape: ParticleShape.glow, blend: BlendMode.plus);
  }

  void _strip(
    Canvas canvas,
    _Ribbon r,
    double wide,
    double strong,
    double white,
  ) {
    final n = r.dabs.length;
    final points = Float32List(n * 6);
    final tints = Int32List(n * 3);
    var nx = 0.0, ny = 0.0;
    for (var i = 0; i < n; i++) {
      final d = r.dabs[i];
      final a = r.dabs[math.max(0, i - 2)].at;
      final b = r.dabs[math.min(n - 1, i + 2)].at;
      final way = b - a;
      final l = way.distance;
      if (l > 0.01) {
        nx = -way.dy / l;
        ny = way.dx / l;
      }
      final left = 1 - d.age / light._life;
      final cool = left <= 0 ? 0.0 : math.pow(left, 1.4).toDouble();
      // Both ends taper to a point.
      final end = math.min(1.0, math.min(i + 0.3, n - 1 - i + 2.5) / 7);
      final w = d.width * wide * (0.3 + 0.7 * left.clamp(0, 1)) * end / 2;
      final tone = Color.lerp(
        light._tone(d.along + r.shift),
        const Color(0xFFFFFFFF),
        white * cool,
      )!;
      points
        ..[i * 6] = d.at.dx + nx * w
        ..[i * 6 + 1] = d.at.dy + ny * w
        ..[i * 6 + 2] = d.at.dx
        ..[i * 6 + 3] = d.at.dy
        ..[i * 6 + 4] = d.at.dx - nx * w
        ..[i * 6 + 5] = d.at.dy - ny * w;
      tints
        ..[i * 3] = tone.withValues(alpha: 0).toARGB32()
        ..[i * 3 + 1] = tone.withValues(alpha: cool * strong).toARGB32()
        ..[i * 3 + 2] = tints[i * 3];
    }
    final indices = Uint16List((n - 1) * 12);
    var o = 0;
    for (var i = 0; i < n - 1; i++) {
      for (final (a, b) in const [(0, 1), (1, 2)]) {
        indices
          ..[o++] = i * 3 + a
          ..[o++] = i * 3 + b
          ..[o++] = i * 3 + 3 + a
          ..[o++] = i * 3 + b
          ..[o++] = i * 3 + 3 + b
          ..[o++] = i * 3 + 3 + a;
      }
    }
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      points,
      colors: tints,
      indices: indices,
    );
    canvas.drawVertices(
      mesh,
      BlendMode.dst,
      Paint()..blendMode = BlendMode.plus,
    );
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.config != config;
}
