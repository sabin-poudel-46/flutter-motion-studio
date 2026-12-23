import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Page route that opens as a growing circle from a point on screen.
class CircularRevealRoute<T> extends PageRouteBuilder<T> {
  /// Creates a reveal centred on [origin], in global coordinates.
  CircularRevealRoute({
    /// Builds the page.
    required WidgetBuilder builder,

    /// Centre of the circle in global coordinates. See [centerOf].
    required Offset origin,

    /// Radius of the first frame, usually that of the trigger.
    double startRadius = 0,

    /// Colour that washes out as the page opens.
    Color? color,

    /// Length of the reveal.
    Duration duration = const Duration(milliseconds: 620),
    super.settings,
  }) : super(
         transitionDuration: duration,
         reverseTransitionDuration: duration * 0.75,
         opaque: false,
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, _, child) {
           if (Motion.reduced(context)) {
             return FadeTransition(opacity: animation, child: child);
           }
           final curved = CurvedAnimation(
             parent: animation,
             curve: MotionCurves.move,
             reverseCurve: MotionCurves.move.flipped,
           );
           return AnimatedBuilder(
             animation: curved,
             child: child,
             builder: (context, child) {
               final overlay = Navigator.of(
                 context,
               ).overlay?.context.findRenderObject();
               final local = overlay is RenderBox
                   ? overlay.globalToLocal(origin)
                   : origin;
               return ClipPath(
                 clipper: _CircleClipper(local, startRadius, curved.value),
                 child: Stack(
                   fit: StackFit.passthrough,
                   children: [
                     child!,
                     // The trigger's colour washes out to uncover the page.
                     if (color != null)
                       Positioned.fill(
                         child: IgnorePointer(
                           child: ColoredBox(
                             color: color.withValues(
                               alpha:
                                   1 -
                                   const Interval(
                                     0.15,
                                     0.7,
                                   ).transform(curved.value),
                             ),
                           ),
                         ),
                       ),
                   ],
                 ),
               );
             },
           );
         },
       );

  /// Global centre of the widget that owns [context].
  static Offset centerOf(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }
}

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper(this.center, this.startRadius, this.t);

  final Offset center;
  final double startRadius;
  final double t;

  @override
  Path getClip(Size size) {
    if (t >= 1) return Path()..addRect(Offset.zero & size);
    final far = [
      size.topLeft(Offset.zero),
      size.topRight(Offset.zero),
      size.bottomLeft(Offset.zero),
      size.bottomRight(Offset.zero),
    ].map((corner) => (corner - center).distance).reduce(math.max);
    return Path()..addOval(
      Rect.fromCircle(
        center: center,
        radius: startRadius + (far - startRadius) * t,
      ),
    );
  }

  @override
  bool shouldReclip(_CircleClipper old) => old.t != t || old.center != center;
}
