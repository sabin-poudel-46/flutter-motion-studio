import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A sheet of dots on springs that dents under a finger and ripples when hit.
class DotField extends StatefulWidget {
  /// Creates an interactive dot field.
  const DotField({
    super.key,
    this.spacing = 20,
    this.dotSize = 2.6,
    this.color,
    this.activeColor = const Color(0xFFF0442E),
    this.reach = 92,
    this.force = 30,
    this.stiffness = 170,
    this.damping = 11,
    this.child,
  });

  /// Distance between dots.
  final double spacing;

  /// Dot radius at rest.
  final double dotSize;

  /// Dot colour at rest.
  final Color? color;

  /// Colour of fully displaced dots.
  final Color activeColor;

  /// Reach of a touch.
  final double reach;

  /// Displacement directly beside the finger.
  final double force;

  /// Spring stiffness returning dots to the grid.
  final double stiffness;

  /// Spring damping. Lower values ring for longer.
  final double damping;

  /// Foreground content.
  final Widget? child;

  @override
  State<DotField> createState() => _DotFieldState();
}

class _DotFieldState extends State<DotField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  final _Sheet _sheet = _Sheet();
  Duration _last = Duration.zero;

  void _touch(Offset? position) {
    if (!mounted) return;
    _sheet.touch = position;
    // The ticker sleeps whenever the sheet is flat.
    if (!_ticker.isActive && !Motion.reduced(context)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = elapsed;
    if (!_sheet.step(dt, widget)) _ticker.stop();
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      _sheet.strike(e.localPosition);
      _touch(e.localPosition);
    },
    onPointerMove: (e) => _touch(e.localPosition),
    onPointerHover: (e) => _touch(e.localPosition),
    onPointerUp: (_) => _touch(null),
    onPointerCancel: (_) => _touch(null),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _SheetPainter(
                _sheet,
                widget,
                widget.color ?? Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
        ),
        ?widget.child,
      ],
    ),
  );
}

class _Sheet extends ChangeNotifier {
  int columns = 0;
  int rows = 0;
  Offset origin = Offset.zero;
  double _spacing = 0;
  Size _size = Size.zero;

  // Flat typed lists keep the per-frame loop free of allocations.
  Float32List dx = Float32List(0);
  Float32List dy = Float32List(0);
  Float32List _vx = Float32List(0);
  Float32List _vy = Float32List(0);
  Offset? touch;
  final List<(Offset, double)> _rings = [];

  void layout(Size size, double spacing) {
    if (size == _size && spacing == _spacing) return;
    _size = size;
    _spacing = spacing;
    columns = (size.width / spacing).floor() + 1;
    rows = (size.height / spacing).floor() + 1;
    origin = Offset(
      (size.width - (columns - 1) * spacing) / 2,
      (size.height - (rows - 1) * spacing) / 2,
    );
    final n = columns * rows;
    dx = Float32List(n);
    dy = Float32List(n);
    _vx = Float32List(n);
    _vy = Float32List(n);
  }

  void strike(Offset position) => _rings.add((position, 0));

  /// Advances the simulation. Returns false once everything is at rest.
  bool step(double dt, DotField config) {
    for (var i = 0; i < _rings.length; i++) {
      _rings[i] = (_rings[i].$1, _rings[i].$2 + dt);
    }
    _rings.removeWhere((ring) => ring.$2 > 1.1);
    var energy = 0.0;
    final decay = math.exp(-config.damping * dt);
    for (var i = 0; i < dx.length; i++) {
      final hx = origin.dx + (i % columns) * _spacing;
      final hy = origin.dy + (i ~/ columns) * _spacing;
      var tx = 0.0;
      var ty = 0.0;
      final point = touch;
      if (point != null) {
        final ax = hx - point.dx;
        final ay = hy - point.dy;
        final d = math.sqrt(ax * ax + ay * ay);
        if (d < config.reach && d > 0.01) {
          final f = 1 - d / config.reach;
          tx = ax / d * config.force * f * f * 1.6;
          ty = ay / d * config.force * f * f * 1.6;
        }
      }
      for (final (center, age) in _rings) {
        final ax = hx - center.dx;
        final ay = hy - center.dy;
        final d = math.sqrt(ax * ax + ay * ay);
        final front = (d - age * 330).abs();
        if (front < 34 && d > 0.01) {
          final kick = (1 - front / 34) * (1 - age / 1.1) * 1900 * dt;
          _vx[i] += ax / d * kick;
          _vy[i] += ay / d * kick;
        }
      }
      _vx[i] = (_vx[i] + (tx - dx[i]) * config.stiffness * dt) * decay;
      _vy[i] = (_vy[i] + (ty - dy[i]) * config.stiffness * dt) * decay;
      dx[i] += _vx[i] * dt;
      dy[i] += _vy[i] * dt;
      energy = math.max(energy, dx[i].abs() + dy[i].abs() + _vx[i].abs() * 0.1);
    }
    final awake = touch != null || _rings.isNotEmpty || energy > 0.05;
    if (!awake) {
      dx.fillRange(0, dx.length, 0);
      dy.fillRange(0, dy.length, 0);
    }
    notifyListeners();
    return awake;
  }
}

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.sheet, this.config, this.color) : super(repaint: sheet);

  final _Sheet sheet;
  final DotField config;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    sheet.layout(size, config.spacing);
    canvas.clipRect(Offset.zero & size);
    final paint = Paint();
    for (var i = 0; i < sheet.dx.length; i++) {
      final x = sheet.dx[i];
      final y = sheet.dy[i];
      final heat = (math.sqrt(x * x + y * y) / config.force * 1.5).clamp(
        0.0,
        1.0,
      );
      paint.color = heat < 0.02
          ? color
          : Color.lerp(color, config.activeColor, heat)!;
      canvas.drawCircle(
        Offset(
          sheet.origin.dx + (i % sheet.columns) * config.spacing + x,
          sheet.origin.dy + (i ~/ sheet.columns) * config.spacing + y,
        ),
        config.dotSize * (1 + heat * 0.9),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.config != config || old.color != color;
}
