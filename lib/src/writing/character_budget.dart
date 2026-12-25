import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A ring that fills as you write, starts counting when room runs short, and
/// objects when you go over.
class CharacterBudget extends StatelessWidget {
  /// Creates a character budget.
  const CharacterBudget({
    super.key,
    required this.used,
    required this.limit,
    this.warnAt = 20,
    this.size = 44,
    this.color,
    this.warningColor = const Color(0xFFC77A12),
    this.errorColor = const Color(0xFFC0392B),
    this.trackColor,
    this.textStyle,
  }) : assert(limit > 0);

  /// Characters written.
  final int used;

  /// Characters allowed.
  final int limit;

  /// Remaining characters from which the number is shown.
  final int warnAt;

  /// Size of the ring once it counts. Before that it is smaller.
  final double size;

  /// Colour while there is room. Defaults to primary.
  final Color? color;

  /// Colour when room runs short.
  final Color warningColor;

  /// Colour when over the limit.
  final Color errorColor;

  /// Colour of the empty ring.
  final Color? trackColor;

  /// Style of the number.
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final left = limit - used;
    final close = left <= warnAt;
    final over = left < 0;
    final tint = over
        ? errorColor
        : close
        ? warningColor
        : color ?? scheme.primary;
    final quick = Motion.duration(context, const Duration(milliseconds: 240));
    return Semantics(
      label: over
          ? '${-left} characters over the limit'
          : '$left characters left',
      liveRegion: close,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        // Every character past the limit pushes the ring to the other side.
        child: SpringBuilder(
          value: over ? (left.isEven ? 1 : -1) * 0.5 : 0,
          spring: MotionSprings.elastic,
          builder: (context, shove, child) =>
              Transform.translate(offset: Offset(shove * 3.2, 0), child: child),
          child: SpringBuilder(
            value: close ? 1 : 0.6,
            spring: MotionSprings.bouncy,
            builder: (context, scale, _) => SpringBuilder(
              value: math.min(1, used / limit),
              spring: MotionSprings.smooth,
              builder: (context, fill, child) => TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: tint),
                duration: quick,
                builder: (context, c, child) => CustomPaint(
                  painter: _BudgetPainter(
                    fill,
                    scale,
                    c!,
                    trackColor ?? scheme.onSurface.withValues(alpha: 0.14),
                  ),
                  child: child,
                ),
                child: child,
              ),
              child: Center(
                child: AnimatedOpacity(
                  opacity: close ? 1 : 0,
                  duration: quick,
                  child: Text(
                    '$left',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: size * 0.33,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: over ? errorColor : scheme.onSurface,
                    ).merge(textStyle),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BudgetPainter extends CustomPainter {
  _BudgetPainter(this.fill, this.scale, this.color, this.track);
  final double fill;
  final double scale;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.shortestSide * 0.075;
    final r = (size.shortestSide / 2 - wide) * scale;
    final c = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(c, r, pen);
    if (fill <= 0.002) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      math.pi * 2 * fill.clamp(0, 1),
      false,
      pen..color = color,
    );
  }

  @override
  bool shouldRepaint(_BudgetPainter old) =>
      old.fill != fill ||
      old.scale != scale ||
      old.color != color ||
      old.track != track;
}
