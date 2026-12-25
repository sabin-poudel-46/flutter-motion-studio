import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A [Hero] that travels along an arc, lifts off the page and lands softly.
///
/// Drop-in for [Hero]: wrap the element on both routes with the same [tag].
class ArcHero extends StatelessWidget {
  /// Creates an arcing hero.
  const ArcHero({
    super.key,
    required this.tag,
    required this.child,
    this.radius = 20,
    this.targetRadius,
    this.elevation = 18,
  });

  /// Identifies the element across routes.
  final Object tag;

  /// The shared element.
  final Widget child;

  /// Corner radius on this route.
  final double radius;

  /// Corner radius on the other route. Defaults to [radius].
  final double? targetRadius;

  /// Shadow depth at the top of the flight.
  final double elevation;

  @override
  Widget build(BuildContext context) => Hero(
    tag: tag,
    createRectTween: (begin, end) => _SoftArcTween(begin: begin, end: end),
    flightShuttleBuilder: (context, animation, direction, from, to) {
      final hero = (direction == HeroFlightDirection.push ? to : from).widget;
      final other = (direction == HeroFlightDirection.push ? from : to).widget;
      final inner = hero is Hero ? hero.child : child;
      final fromRadius = other is Hero ? _radiusOf(other.child) : null;
      final toRadius = _radiusOf(inner) ?? radius;
      return AnimatedBuilder(
        animation: animation,
        child: inner is ClipRRect ? inner.child : inner,
        builder: (context, child) {
          final t = MotionCurves.move.transform(animation.value);
          final lift = 4 * animation.value * (1 - animation.value);
          final r =
              (fromRadius ?? targetRadius ?? radius) * (1 - t) + toRadius * t;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r),
              boxShadow: [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.28 * lift),
                  blurRadius: elevation * 1.6 * lift,
                  offset: Offset(0, elevation * 0.7 * lift),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(r),
              child: child,
            ),
          );
        },
      );
    },
    child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: child),
  );

  static double? _radiusOf(Widget widget) {
    if (widget is! ClipRRect) return null;
    final r = widget.borderRadius;
    return r is BorderRadius ? r.topLeft.x : null;
  }
}

class _SoftArcTween extends RectTween {
  _SoftArcTween({super.begin, super.end});

  late final MaterialRectArcTween _arc = MaterialRectArcTween(
    begin: begin,
    end: end,
  );

  @override
  Rect lerp(double t) => _arc.lerp(MotionCurves.move.transform(t));
}
