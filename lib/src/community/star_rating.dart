import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Stars you paint with a finger. Each one hops as the colour reaches it.
class StarRating extends StatelessWidget {
  /// Creates a rating.
  const StarRating({
    super.key,
    required this.value,
    this.onChanged,
    this.count = 5,
    this.size = 44,
    this.gap = 6,
    this.halves = true,
    this.color = const Color(0xFFE8A317),
    this.emptyColor,
    this.semanticLabel = 'Rating',
  }) : assert(count > 0);

  /// Stars given.
  final double value;

  /// Called with a new rating. Null makes it read-only.
  final ValueChanged<double>? onChanged;

  /// Number of stars.
  final int count;

  /// Size of a star.
  final double size;

  /// Space between stars.
  final double gap;

  /// Whether half stars can be given.
  final bool halves;

  /// Colour of a filled star.
  final Color color;

  /// Colour of an empty star.
  final Color? emptyColor;

  /// Accessibility label.
  final String semanticLabel;

  void _to(double x) {
    final step = halves ? 0.5 : 1.0;
    final raw = x / (size + gap);
    final next = ((raw / step).ceil() * step).clamp(0.0, count.toDouble());
    if (next != value) onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final step = halves ? 0.5 : 1.0;
    final set = onChanged;
    String say(double v) =>
        '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} of $count';
    final up = math.min(count.toDouble(), value + step);
    final down = math.max(0.0, value - step);
    final empty =
        emptyColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.15);
    return Semantics(
      label: semanticLabel,
      value: say(value),
      slider: set != null,
      increasedValue: set == null ? null : say(up),
      decreasedValue: set == null ? null : say(down),
      onIncrease: set == null ? null : () => set(up),
      onDecrease: set == null ? null : () => set(down),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: set == null ? null : (d) => _to(d.localPosition.dx),
        onHorizontalDragUpdate: set == null
            ? null
            : (d) => _to(d.localPosition.dx),
        child: SizedBox(
          height: math.max(size, 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: EdgeInsets.only(right: i == count - 1 ? 0 : gap),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (value - i).clamp(0.0, 1.0)),
                    // Further stars take longer, so the colour runs along.
                    duration: Motion.duration(
                      context,
                      Duration(milliseconds: 200 + 45 * i),
                    ),
                    curve: Curves.easeOutCubic,
                    builder: (context, fill, _) => SpringBuilder(
                      value: value > i ? 1 : 0,
                      spring: MotionSprings.elastic,
                      builder: (context, pop, _) => Transform.rotate(
                        angle: (pop - (value > i ? 1 : 0)) * 0.5,
                        child: Transform.scale(
                          scale: math.max(0.5, 0.84 + 0.16 * pop),
                          child: CustomPaint(
                            size: Size.square(size),
                            painter: _StarPainter(fill, color, empty),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.fill, this.color, this.empty);
  final double fill;
  final Color color;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final p =
          Offset(math.cos(a), math.sin(a)) * (r * (i.isEven ? 0.84 : 0.44)) +
          Offset(r, r * 1.05);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    // The stroke rounds the points.
    void draw(Color c) {
      if (c.a < 1) {
        canvas.drawPath(star, Paint()..color = c);
        return;
      }
      canvas
        ..drawPath(star, Paint()..color = c)
        ..drawPath(
          star,
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.2
            ..strokeJoin = StrokeJoin.round,
        );
    }

    if (fill < 1) draw(empty);
    if (fill <= 0) return;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * fill, size.height));
    draw(color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.fill != fill || old.color != color || old.empty != empty;
}
