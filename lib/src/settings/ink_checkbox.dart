import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Checkbox that fills like ink and draws its tick by hand.
class InkCheckbox extends StatelessWidget {
  /// Creates a checkbox, optionally with a [label].
  const InkCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.size = 28,
    this.color,
    this.checkColor = Colors.white,
    this.strikeLabel = false,
    this.duration = const Duration(milliseconds: 520),
    this.labelStyle,
  });

  /// Whether the box is ticked.
  final bool value;

  /// Called with the new value. Null disables the box.
  final ValueChanged<bool>? onChanged;

  /// Text beside the box.
  final String? label;

  /// Box size.
  final double size;

  /// Fill colour. Defaults to primary.
  final Color? color;

  /// Tick colour.
  final Color checkColor;

  /// Whether ticking also strikes through the label, for to-do lists.
  final bool strikeLabel;

  /// Length of the full sequence.
  final Duration duration;

  /// Label style.
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color ?? scheme.primary;
    final enabled = onChanged != null;
    final style = DefaultTextStyle.of(context).style
        .copyWith(fontSize: 16, color: scheme.onSurface)
        .merge(labelStyle);
    return Semantics(
      checked: value,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? () => onChanged!(!value) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: value ? 1 : 0),
            duration: Motion.duration(
              context,
              value ? duration : duration * 0.5,
            ),
            builder: (context, t, _) => Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: label == null
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                CustomPaint(
                  size: Size.square(size),
                  painter: _CheckPainter(t, fill, checkColor, scheme.outline),
                ),
                if (label != null) ...[
                  SizedBox(width: size * 0.5),
                  Flexible(
                    child: CustomPaint(
                      foregroundPainter: strikeLabel
                          ? _StrikePainter(
                              const Interval(
                                0.35,
                                1,
                                curve: MotionCurves.move,
                              ).transform(t),
                              scheme.onSurfaceVariant,
                            )
                          : null,
                      child: Text(
                        label!,
                        style: style.copyWith(
                          color: strikeLabel
                              ? Color.lerp(
                                  style.color,
                                  scheme.onSurfaceVariant,
                                  t,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.fill, this.check, this.outline);

  final double t;
  final Color fill;
  final Color check;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    final c = size.center(Offset.zero);
    final ink = const Interval(0, 0.5, curve: Curves.easeOut).transform(t);
    final draw = const Interval(0.3, 0.8, curve: Curves.easeOut).transform(t);
    // Dips as the ink lands, then recovers past its resting size.
    final scale = 1 - 0.14 * math.sin(math.pi * 2 * t) * (1 - t * 0.4);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(scale)
      ..translate(-c.dx, -c.dy);
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: u * 0.92, height: u * 0.92),
      Radius.circular(u * 0.3),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.075
        ..color = Color.lerp(outline, fill, ink)!,
    );
    if (ink > 0) {
      canvas
        ..save()
        ..clipRRect(box)
        ..drawCircle(c, u * 0.72 * ink, Paint()..color = fill)
        ..restore();
    }
    if (draw > 0) {
      final path = Path()
        ..moveTo(c.dx - u * 0.2, c.dy + u * 0.02)
        ..lineTo(c.dx - u * 0.05, c.dy + u * 0.17)
        ..lineTo(c.dx + u * 0.22, c.dy - u * 0.15);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * draw),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.11
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = check,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.t != t || old.fill != fill || old.outline != outline;
}

class _StrikePainter extends CustomPainter {
  _StrikePainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final y = size.height * 0.54;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width * t, y),
      Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrikePainter old) => old.t != t || old.color != color;
}
