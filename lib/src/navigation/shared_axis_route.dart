import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Relationship between two pages, expressed as a direction of travel.
enum SharedAxis {
  /// Siblings, such as steps of a wizard.
  horizontal,

  /// Parent above child, such as a feed and its detail.
  vertical,

  /// Deeper into a hierarchy. Pages scale past the viewer.
  depth,

  /// No spatial relationship. The old page fades out before the new one in.
  fadeThrough,
}

/// Page route in which both pages move together along one axis.
class SharedAxisRoute<T> extends PageRouteBuilder<T> {
  /// Creates a shared-axis route.
  SharedAxisRoute({
    /// Builds the page.
    required WidgetBuilder builder,
    this.axis = SharedAxis.horizontal,
    this.distance = 36,

    /// Length of the transition.
    Duration duration = const Duration(milliseconds: 420),
    super.settings,
  }) : super(
         transitionDuration: duration,
         reverseTransitionDuration: duration * 0.85,
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, secondary, child) =>
             SharedAxisTransition(
               animation: animation,
               secondaryAnimation: secondary,
               axis: axis,
               distance: distance,
               child: child,
             ),
       );

  /// Direction of travel.
  final SharedAxis axis;

  /// Travel in logical pixels.
  final double distance;
}

/// The transition behind [SharedAxisRoute], usable with any page builder.
class SharedAxisTransition extends StatelessWidget {
  /// Creates a shared-axis transition.
  const SharedAxisTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.axis,
    required this.child,
    this.distance = 36,
  });

  /// Progress of this page entering.
  final Animation<double> animation;

  /// Progress of another page covering this one.
  final Animation<double> secondaryAnimation;

  /// Direction of travel.
  final SharedAxis axis;

  /// Travel in logical pixels.
  final double distance;

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final enter = MotionCurves.move.transform(animation.value);
        final leave = MotionCurves.move.transform(secondaryAnimation.value);
        // Outgoing content is gone by 35%, so two pages of text never mix.
        final opacity =
            const Interval(0.3, 1).transform(animation.value) *
            (1 - const Interval(0, 0.35).transform(secondaryAnimation.value));
        final travel = reduced ? 0.0 : distance * ((1 - enter) - leave);
        Widget result = Opacity(opacity: opacity, child: child);
        switch (axis) {
          case SharedAxis.horizontal:
            result = Transform.translate(
              offset: Offset(travel, 0),
              child: result,
            );
          case SharedAxis.vertical:
            result = Transform.translate(
              offset: Offset(0, travel),
              child: result,
            );
          case SharedAxis.depth:
            final scale = reduced ? 1.0 : 0.82 + 0.18 * enter + 0.12 * leave;
            result = Transform.scale(scale: scale, child: result);
          case SharedAxis.fadeThrough:
            final scale = reduced ? 1.0 : 0.94 + 0.06 * enter;
            result = Transform.scale(scale: scale, child: result);
        }
        // Backdrop so the previous route never shows through a fading page.
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor.withValues(
            alpha: const Interval(0, 0.35).transform(animation.value),
          ),
          child: result,
        );
      },
    );
  }
}
