import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// A page that can be dragged away to go back.
///
/// The page shrinks and rounds off as it follows the finger, uncovering the
/// previous route before the user has committed.
class DragDismissRoute<T> extends PageRoute<T> {
  /// Creates a dismissible page.
  DragDismissRoute({
    required this.builder,
    this.dismissDistance = 140,
    this.minScale = 0.72,
    this.radius = 32,
    this.barrier = const Color(0x99000000),
    this.duration = const Duration(milliseconds: 440),
    super.settings,
  });

  /// Builds the page.
  final WidgetBuilder builder;

  /// Drag distance that commits to going back.
  final double dismissDistance;

  /// Page scale at [dismissDistance] and beyond.
  final double minScale;

  /// Corner radius while dragged.
  final double radius;

  /// Dim over the previous route.
  final Color barrier;

  /// Length of the opening transition.
  final Duration duration;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  bool get opaque => false;
  @override
  Duration get transitionDuration => duration;
  @override
  Duration get reverseTransitionDuration => duration * 0.8;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _DragPage<T>(route: this, child: builder(context));
}

class _DragPage<T> extends StatefulWidget {
  const _DragPage({required this.route, required this.child});

  final DragDismissRoute<T> route;
  final Widget child;

  @override
  State<_DragPage<T>> createState() => _DragPageState<T>();
}

class _DragPageState<T> extends State<_DragPage<T>>
    with TickerProviderStateMixin {
  late final AnimationController _dx = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _dy = AnimationController.unbounded(
    vsync: this,
  );
  bool _leaving = false;

  void _end(DragEndDetails details) {
    final v = details.velocity.pixelsPerSecond;
    final distance = Offset(_dx.value, _dy.value).distance;
    if (!_leaving && (distance > widget.route.dismissDistance || v.dy > 900)) {
      _leaving = true;
      Navigator.of(context).pop();
      return;
    }
    for (final (c, velocity) in [(_dx, v.dx), (_dy, v.dy)]) {
      if (Motion.reduced(context)) {
        c.value = 0;
      } else {
        c.animateWith(
          SpringSimulation(
            MotionSprings.snappy,
            c.value,
            0,
            velocity,
            snapToEnd: true,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _dx.dispose();
    _dy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final animation = route.animation!;
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: Listenable.merge([animation, _dx, _dy]),
        child: GestureDetector(
          onVerticalDragStart: (_) {
            _dx.stop();
            _dy.stop();
          },
          onVerticalDragUpdate: (d) {
            if (_leaving) return;
            // Upward travel resists; there is nothing to reveal that way.
            final up = _dy.value + d.delta.dy < 0;
            _dy.value += d.delta.dy * (up ? 0.25 : 1);
          },
          onVerticalDragEnd: _end,
          child: Listener(
            // The drag is claimed vertically but the page follows both axes.
            onPointerMove: (e) {
              if (_dy.value > 4 && !_leaving) {
                _dx.value += e.localDelta.dx * 0.6;
              }
            },
            child: widget.child,
          ),
        ),
        builder: (context, page) {
          final enter = _leaving
              ? Curves.easeIn.transform(animation.value)
              : MotionCurves.enter.transform(animation.value);
          final drag = Offset(_dx.value, _dy.value);
          final pull = (drag.distance / route.dismissDistance).clamp(0.0, 1.0);
          final scale =
              1 - (1 - route.minScale) * Curves.easeOut.transform(pull);
          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: route.barrier.withValues(
                    alpha: route.barrier.a * animation.value * (1 - pull * 0.6),
                  ),
                ),
              ),
              Transform.translate(
                offset: drag + Offset(0, box.maxHeight * (1 - enter)),
                child: Transform.scale(
                  scale: scale,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      route.radius * (pull + (1 - enter)).clamp(0, 1),
                    ),
                    child: page,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
