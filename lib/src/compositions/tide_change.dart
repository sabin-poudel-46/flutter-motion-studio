import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/changeover.dart';
import '../core/shading.dart';

/// Floods one scene to turn it into another.
///
/// Give [child] another key and water rises over it, with foam and a second
/// wave behind. The next scene is already down there, bent and swaying, and
/// becomes clear as the water comes to rest. Scenes may be moving themselves.
class TideChange extends StatefulWidget {
  /// Creates a scene that can be flooded.
  const TideChange({
    super.key,
    required this.child,
    this.waterColor = const Color(0xFF0E6E8C),
    this.foamColor = const Color(0xFFE9FBF6),
    this.swell = 1,
    this.live = false,
    this.duration = const Duration(milliseconds: 3200),
    this.onSettled,
  });

  /// The scene. A new key starts a change.
  final Widget child;

  /// Colour of deep water.
  final Color waterColor;

  /// Colour of foam and glints.
  final Color foamColor;

  /// Height of the waves.
  final double swell;

  /// Whether the arriving scene moves during the change. It is then captured
  /// for every frame.
  final bool live;

  /// Length of the flood.
  final Duration duration;

  /// Called when the new scene is clear.
  final VoidCallback? onSettled;

  @override
  State<TideChange> createState() => _TideChangeState();
}

class _TideChangeState extends ChangeoverState<TideChange> {
  static const _flow = Cubic(0.42, 0.02, 0.4, 1);

  @override
  Widget childOf(TideChange widget) => widget.child;

  @override
  Duration get duration => widget.duration;

  @override
  void ended() => widget.onSettled?.call();

  @override
  bool get leavingOnTop => false;

  double get _progress => _flow.transform(change.value);

  @override
  Widget wrapLeaving(Widget child) => _effect(child, arriving: false);

  @override
  Widget wrapArriving(Widget child) => _effect(child, arriving: true);

  Widget _effect(Widget child, {required bool arriving}) => ShaderEffect(
    name: 'tide_change',
    repaint: change,
    live: widget.live,
    active: () => arriving && changing && change.value < 1,
    uniforms: (u, size) => u
      ..number(_progress)
      ..number(change.value * widget.duration.inMilliseconds / 1000)
      ..number(widget.swell * (0.3 + 0.7 * math.sin(change.value * math.pi)))
      ..color(widget.waterColor)
      ..color(widget.foamColor),
    fallback: _paintFlood,
    child: child,
  );

  /// A plain wave with the new scene inside, for devices without shaders.
  void _paintFlood(Canvas canvas, Size size, ui.Image image) {
    final level = size.height * (1.1 - 1.25 * _progress);
    final time = change.value * widget.duration.inMilliseconds / 1000;
    Path wave(double lift, double phase) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 40; i++) {
        final x = i / 40;
        path.lineTo(
          x * size.width,
          level -
              lift +
              math.sin(x * 7 + time * 2.6 + phase) *
                  size.shortestSide *
                  0.04 *
                  widget.swell,
        );
      }
      return path
        ..lineTo(size.width, size.height)
        ..close();
    }

    final front = wave(0, 0);
    canvas
      ..drawPath(
        wave(size.shortestSide * 0.04, 2),
        Paint()..color = widget.waterColor,
      )
      ..save()
      ..clipPath(front);
    paintWhole(canvas, image, Offset.zero & size);
    canvas
      ..drawPath(
        front,
        Paint()
          ..color = widget.waterColor.withValues(
            alpha: 0.6 * (1 - _progress).clamp(0, 1),
          ),
      )
      ..restore()
      ..drawPath(
        front,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = widget.foamColor.withValues(
            alpha: (2 * (1 - _progress)).clamp(0, 1),
          ),
      );
  }
}
