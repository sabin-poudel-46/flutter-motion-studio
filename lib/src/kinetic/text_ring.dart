import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/space.dart';

/// Words on a band that circles its child in space.
///
/// Letters pass behind the child and come round in front of it again, with
/// true perspective. Drag to spin the band.
class TextRing extends StatefulWidget {
  /// Creates a band around [child].
  const TextRing(
    this.text, {
    super.key,
    required this.child,
    this.style = const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
    this.radius = 0.42,
    this.tilt = 0.32,
    this.roll = -0.12,
    this.spin = 0.7,
    this.backColor,
    this.rings = 1,
  });

  /// The words. Repeated as often as fits, with a gap between repeats.
  final String text;

  /// What the band circles.
  final Widget child;

  /// Style of the letters.
  final TextStyle style;

  /// Radius as a fraction of the width.
  final double radius;

  /// How far the band is tipped towards the viewer, in radians.
  final double tilt;

  /// How far it leans to one side, in radians.
  final double roll;

  /// Turning speed when left alone, in radians per second.
  final double spin;

  /// Colour of letters at the back. Defaults to a faded version of the front.
  final Color? backColor;

  /// Number of bands, stacked and turning opposite ways.
  final int rings;

  @override
  State<TextRing> createState() => _TextRingState();
}

class _TextRingState extends State<TextRing> with MotionTickers, SceneClock {
  late final Spin _spin = Spin(pitch: widget.tilt);

  @override
  bool get awake =>
      widget.spin != 0 ||
      _spin.held ||
      _spin.yawRate.abs() > 0.004 ||
      (_spin.pitch - widget.tilt).abs() > 0.002;

  @override
  void advance(double dt) =>
      _spin.step(dt, idle: widget.spin, level: widget.tilt);

  @override
  void didUpdateWidget(TextRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    Widget half({required bool front}) => RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _RingPainter(this, widget, style, frame, front: front),
      ),
    );
    return Semantics(
      label: widget.text,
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            half(front: false),
            Center(child: widget.child),
            IgnorePointer(child: half(front: true)),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(
    this.ring,
    this.config,
    this.style,
    Listenable frame, {
    required this.front,
  }) : super(repaint: frame);

  final _TextRingState ring;
  final TextRing config;
  final TextStyle style;
  final bool front;
  final Camera3 _camera = Camera3();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = config.radius * size.width;
    if (radius < 1 || config.text.isEmpty) return;
    final color = style.color ?? const Color(0xFF000000);
    final paint = front
        ? color
        : config.backColor ?? color.withValues(alpha: color.a * 0.28);
    final letters = [
      for (final c in '${config.text}  '.characters)
        TextPainter(
          text: TextSpan(
            text: c,
            style: style.copyWith(color: paint, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    var length = 0.0;
    for (final l in letters) {
      length += l.width;
    }
    final repeats = math.max(1, (math.pi * 2 * radius / length).round());
    // The band is stretched the last little bit to close without a seam.
    final fit = math.pi * 2 * radius / (length * repeats);
    final c = size.center(Offset.zero);
    _camera.distance = radius * 4.2;
    final em = letters.first.height;
    for (var r = 0; r < config.rings; r++) {
      final way = r.isEven ? 1.0 : -1.0;
      _camera.aim(
        ring._spin.yaw * way + r * 0.5,
        ring._spin.pitch,
        config.roll,
      );
      final level = (r - (config.rings - 1) / 2) * em * 1.12;
      var at = 0.0;
      for (var i = 0; i < letters.length * repeats; i++) {
        final letter = letters[i % letters.length];
        final w = letter.width * fit;
        final a = (at + w / 2) / radius;
        at += w;
        final nx = math.sin(a), nz = math.cos(a);
        _camera.project(nx * radius, level, nz * radius);
        final facing = _camera.z - level * math.sin(ring._spin.pitch);
        if ((facing > 0) != front) continue;
        final x = _camera.sx, y = _camera.sy, k = _camera.scale;
        // The letter lies in the band: its axes are the tangent and the upright,
        // turned and foreshortened with everything else.
        _camera.turn(nz, 0, -nx);
        final tx = _camera.x, ty = _camera.y;
        _camera.turn(0, 1, 0);
        final ux = _camera.x, uy = _camera.y;
        canvas
          ..save()
          ..transform(
            (Matrix4.identity()
                  ..setEntry(0, 0, tx * k * fit)
                  ..setEntry(1, 0, ty * k * fit)
                  ..setEntry(0, 1, ux * k)
                  ..setEntry(1, 1, uy * k)
                  ..setEntry(0, 3, c.dx + x)
                  ..setEntry(1, 3, c.dy + y))
                .storage,
          );
        letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
        canvas.restore();
      }
    }
    for (final l in letters) {
      l.dispose();
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.config != config || old.style != style;
}
