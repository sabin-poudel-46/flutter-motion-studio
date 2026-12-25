import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/noise.dart';
import '../core/particles.dart';

/// Something that particles can form.
abstract class Figure {
  const Figure._();

  /// Letters, set in [style] and fitted to the width.
  const factory Figure.text(String text, {TextStyle style}) = _TextFigure;

  /// Any shape. [build] receives the size to fill.
  const factory Figure.path(Path Function(Size size) build) = _PathFigure;

  void _paint(Canvas canvas, Size size);
}

class _TextFigure extends Figure {
  const _TextFigure(
    this.text, {
    this.style = const TextStyle(fontWeight: FontWeight.w800),
  }) : super._();
  final String text;
  final TextStyle style;

  @override
  void _paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: 100, color: const Color(0xFFFFFFFF)),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final k = math.min(
      size.width / painter.width,
      size.height / painter.height,
    );
    canvas
      ..translate(
        (size.width - painter.width * k) / 2,
        (size.height - painter.height * k) / 2,
      )
      ..scale(k);
    painter
      ..paint(canvas, Offset.zero)
      ..dispose();
  }

  @override
  bool operator ==(Object other) =>
      other is _TextFigure && other.text == text && other.style == style;

  @override
  int get hashCode => Object.hash(text, style);
}

class _PathFigure extends Figure {
  const _PathFigure(this.build) : super._();
  final Path Function(Size size) build;

  @override
  void _paint(Canvas canvas, Size size) =>
      canvas.drawPath(build(size), Paint()..color = const Color(0xFFFFFFFF));

  @override
  bool operator ==(Object other) =>
      other is _PathFigure && other.build == build;

  @override
  int get hashCode => build.hashCode;
}

/// A cloud of points that takes the shape of words and pictures.
///
/// Change [figure] and the points stream across to form the next one. Null lets
/// them drift. A finger pushes them aside and they find their way back.
class ParticleFigure extends StatefulWidget {
  /// Creates a cloud that fills its box.
  const ParticleFigure({
    super.key,
    required this.figure,
    this.count = 2200,
    this.colors = const [
      Color(0xFFFFB454),
      Color(0xFFFF7A5C),
      Color(0xFFE9E3D2),
    ],
    this.particleSize = 2.6,
    this.shape = ParticleShape.dot,
    this.reach = 62,
    this.padding = const EdgeInsets.all(36),
    this.semanticLabel,
  });

  /// What to form.
  final Figure? figure;

  /// Number of points.
  final int count;

  /// Colours, blended across the figure from left to right.
  final List<Color> colors;

  /// Diameter of a middling point.
  final double particleSize;

  /// Look of a point.
  final ParticleShape shape;

  /// Distance at which a finger pushes points away.
  final double reach;

  /// Space around the figure.
  final EdgeInsets padding;

  /// Accessibility label. Give one when the figure carries meaning.
  final String? semanticLabel;

  @override
  State<ParticleFigure> createState() => _ParticleFigureState();
}

class _ParticleFigureState extends State<ParticleFigure>
    with MotionTickers, SceneClock {
  late ParticlePool _pool = ParticlePool(widget.count);
  late Float32List _tx, _ty, _lag;
  final SmoothNoise _noise = SmoothNoise(4);
  final math.Random _random = math.Random(9);
  Size _size = Size.zero;
  bool _formed = false;
  double _since = 0;
  Offset? _finger;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _allot();
  }

  void _allot() {
    final n = _pool.count;
    _tx = Float32List(n);
    _ty = Float32List(n);
    _lag = Float32List(n);
    for (var i = 0; i < n; i++) {
      _lag[i] = _random.nextDouble();
      _pool
        ..size[i] =
            widget.particleSize *
            (0.6 + 0.9 * math.pow(_random.nextDouble(), 2))
        ..alpha[i] = 0.55 + 0.45 * _random.nextDouble();
    }
  }

  void _layOut(Size size) {
    if (size == _size) return;
    final first = _size.isEmpty;
    _size = size;
    if (first) _strew();
    _form();
  }

  void _strew() {
    for (var i = 0; i < _pool.count; i++) {
      _pool
        ..x[i] = _random.nextDouble() * _size.width
        ..y[i] = _random.nextDouble() * _size.height;
    }
    _colour();
  }

  void _colour() {
    final colors = widget.colors;
    for (var i = 0; i < _pool.count; i++) {
      final x = _formed ? _tx[i] : _pool.x[i];
      final t =
          (x / math.max(1, _size.width)).clamp(0.0, 1.0) * (colors.length - 1);
      final k = math.min(t.floor(), colors.length - 1);
      final next = math.min(k + 1, colors.length - 1);
      _pool.color[i] = Color.lerp(colors[k], colors[next], t - k)!.toARGB32();
    }
  }

  /// Draws the figure small, reads it back and spreads the points over it.
  Future<void> _form() async {
    final request = ++_request;
    final figure = widget.figure;
    if (figure == null || _size.isEmpty) {
      _formed = false;
      _since = 0;
      return;
    }
    final area = widget.padding.deflateRect(Offset.zero & _size);
    if (area.width <= 0 || area.height <= 0) return;
    final k = math.min(1.0, 220 / area.longestSide);
    final w = math.max(1, (area.width * k).round());
    final h = math.max(1, (area.height * k).round());
    final recorder = ui.PictureRecorder();
    figure._paint(
      Canvas(recorder)..scale(w / area.width, h / area.height),
      area.size,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    final data = await image.toByteData();
    image.dispose();
    if (!mounted || request != _request || data == null) return;

    // A low-discrepancy sequence covers the shape evenly, where plain random
    // points would leave clumps and holes.
    final n = _pool.count;
    final found = <(double, double)>[];
    var u = _random.nextDouble(), v = _random.nextDouble();
    for (var tries = 0; found.length < n && tries < n * 60; tries++) {
      u = (u + 0.7548776662) % 1;
      v = (v + 0.5698402910) % 1;
      final px = (u * w).floor(), py = (v * h).floor();
      if (data.getUint8((py * w + px) * 4 + 3) > 110) {
        found.add((area.left + u * area.width, area.top + v * area.height));
      }
    }
    if (found.isEmpty) return;
    // Both sides are put in order round the centre, so neighbours travel
    // together and the crossing looks like a current.
    final c = area.center;
    double turn(double x, double y) => math.atan2(y - c.dy, x - c.dx);
    final goals = [for (var i = 0; i < n; i++) found[i % found.length]]
      ..sort((a, b) => turn(a.$1, a.$2).compareTo(turn(b.$1, b.$2)));
    final order = List.generate(n, (i) => i)
      ..sort(
        (a, b) => turn(
          _pool.x[a],
          _pool.y[a],
        ).compareTo(turn(_pool.x[b], _pool.y[b])),
      );
    for (var i = 0; i < n; i++) {
      _tx[order[i]] = goals[i].$1;
      _ty[order[i]] = goals[i].$2;
    }
    _formed = true;
    _since = 0;
    _colour();
    wake();
  }

  @override
  void didUpdateWidget(ParticleFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count ||
        oldWidget.particleSize != widget.particleSize) {
      _pool = ParticlePool(widget.count);
      _formed = false;
      _allot();
      if (!_size.isEmpty) _strew();
      _form();
    } else if (oldWidget.figure != widget.figure ||
        oldWidget.padding != widget.padding) {
      _form();
    } else if (oldWidget.colors != widget.colors) {
      _colour();
    }
    wake();
  }

  @override
  void advance(double dt) {
    if (_size.isEmpty) return;
    _since += dt;
    final p = _pool;
    final finger = _finger;
    final reach = widget.reach;
    // Loose and swirling while crossing, firm once in place.
    final swirl = math.exp(-_since * 1.5);
    for (var i = 0; i < p.count; i++) {
      final x = p.x[i], y = p.y[i];
      var ax = 0.0, ay = 0.0, drag = 2.4;
      final a =
          _noise.at(x * 0.006, y * 0.006, time * 0.2 + _lag[i] * 0.12) * 7;
      if (_formed) {
        final ready = ((_since - _lag[i] * 0.4) / 0.7).clamp(0.0, 1.0);
        final stiff = 60 * ready;
        drag = 2 + 9 * ready;
        final wander = 950 * swirl * (1 - ready * 0.6) + 14;
        ax = (_tx[i] - x) * stiff + math.cos(a) * wander;
        ay = (_ty[i] - y) * stiff + math.sin(a) * wander;
      } else {
        ax = math.cos(a) * 70 + (_size.width / 2 - x) * 0.18;
        ay = math.sin(a) * 70 + (_size.height / 2 - y) * 0.18;
      }
      if (finger != null) {
        final dx = x - finger.dx, dy = y - finger.dy;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d < reach && d > 0.01) {
          final push = 5200 * (1 - d / reach);
          ax += dx / d * push;
          ay += dy / d * push;
        }
      }
      p.vx[i] += (ax - p.vx[i] * drag) * dt;
      p.vy[i] += (ay - p.vy[i] * drag) * dt;
      p.x[i] = x + p.vx[i] * dt;
      p.y[i] = y + p.vy[i] * dt;
    }
  }

  @override
  void settle() {
    if (!_formed) return;
    for (var i = 0; i < _pool.count; i++) {
      _pool
        ..x[i] = _tx[i]
        ..y[i] = _ty[i]
        ..vx[i] = 0
        ..vy[i] = 0;
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    image: widget.semanticLabel != null,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _finger = e.localPosition,
      onPointerMove: (e) => _finger = e.localPosition,
      onPointerUp: (_) => _finger = null,
      onPointerCancel: (_) => _finger = null,
      child: LayoutBuilder(
        builder: (context, box) {
          _layOut(box.biggest);
          return ClipRect(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _CloudPainter(this, frame),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _CloudPainter extends CustomPainter {
  _CloudPainter(this.cloud, Listenable frame) : super(repaint: frame);
  final _ParticleFigureState cloud;

  @override
  void paint(Canvas canvas, Size size) => cloud._pool.draw(
    canvas,
    shape: cloud.widget.shape,
    blend: cloud.widget.shape == ParticleShape.glow
        ? BlendMode.plus
        : BlendMode.srcOver,
  );

  @override
  bool shouldRepaint(_CloudPainter old) => true;
}
