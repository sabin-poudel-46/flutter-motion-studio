import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';
import '../core/shading.dart';

/// Prints its child in four coloured inks, like an old comic.
///
/// Set [printed] and the picture breaks up into dots. Hold a finger on it to
/// see the original through a glass.
class HalftonePicture extends StatefulWidget {
  /// Creates a print of an opaque [child].
  const HalftonePicture({
    super.key,
    required this.child,
    this.printed = true,
    this.dot = 7,
    this.paper = const Color(0xFFF7EFDC),
    this.lens = 62,
    this.slip = 0.8,
    this.duration = const Duration(milliseconds: 1100),
    this.curve = Curves.easeInOut,
  });

  /// The picture. Expected to fill its box and to hold still.
  final Widget child;

  /// Whether it is printed or plain.
  final bool printed;

  /// Distance between dots in logical pixels.
  final double dot;

  /// Colour of the paper.
  final Color paper;

  /// Radius of the glass. Zero for none.
  final double lens;

  /// How far the plates miss each other.
  final double slip;

  /// Length of the change between plain and printed.
  final Duration duration;

  /// Easing of the change.
  final Curve curve;

  @override
  State<HalftonePicture> createState() => _HalftonePictureState();
}

class _HalftonePictureState extends State<HalftonePicture>
    with MotionTickers, SceneClock {
  late double _print = widget.printed ? 1 : 0;
  Offset _lens = Offset.zero;
  Offset? _finger;
  double _open = 0, _speed = 0;

  @override
  bool get awake =>
      _print != (widget.printed ? 1 : 0) ||
      _finger != null ||
      _open > 0.001 ||
      _speed.abs() > 0.01;

  @override
  void didUpdateWidget(HalftonePicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    wake();
  }

  @override
  void advance(double dt) {
    final step = dt / math.max(0.05, widget.duration.inMilliseconds / 1000);
    _print = (_print + (widget.printed ? step : -step)).clamp(0.0, 1.0);
    final finger = _finger;
    if (finger != null) _lens += (finger - _lens) * math.min(1, dt * 18);
    // The glass pops open on a spring and is put away without one.
    if (finger != null) {
      _speed += ((1 - _open) * 260 - _speed * 20) * dt;
      _open += _speed * dt;
    } else {
      _speed = 0;
      _open = math.max(0, _open - dt * 6);
    }
  }

  @override
  void settle() {
    _print = widget.printed ? 1 : 0;
    _open = _finger == null ? 0 : 1;
    _lens = _finger ?? _lens;
  }

  void _hold(Offset? at) {
    if (widget.lens <= 0) return;
    if (_finger == null && at != null) _lens = at;
    _finger = at;
    wake();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _hold(e.localPosition),
    onPointerMove: (e) => _hold(e.localPosition),
    onPointerUp: (_) => _hold(null),
    onPointerCancel: (_) => _hold(null),
    child: ShaderEffect(
      name: 'halftone_picture',
      repaint: frame,
      active: () => _print > 0,
      uniforms: (u, size) => u
        ..number(math.max(3, widget.dot))
        ..number(widget.curve.transform(_print))
        ..color(widget.paper)
        ..pair(_lens.dx, _lens.dy)
        ..pair(widget.lens * _open, _open > 0 ? 1 : 0)
        ..number(widget.slip),
      fallback: _paintTinted,
      child: widget.child,
    ),
  );

  /// The picture on tinted paper, for devices without shaders.
  void _paintTinted(Canvas canvas, Size size, ui.Image image) {
    final box = Offset.zero & size;
    paintWhole(canvas, image, box);
    canvas.drawRect(
      box,
      Paint()
        ..blendMode = BlendMode.multiply
        ..color = Color.lerp(const Color(0xFFFFFFFF), widget.paper, _print)!,
    );
    if (_open <= 0) return;
    final glass = Rect.fromCircle(center: _lens, radius: widget.lens * _open);
    canvas
      ..save()
      ..clipPath(Path()..addOval(glass));
    paintWhole(canvas, image, box);
    canvas
      ..restore()
      ..drawOval(
        glass,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFFFFF),
      );
  }
}
