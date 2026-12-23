import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// Shows a bottom sheet that stretches when over-pulled and can be flung away.
Future<T?> showElasticSheet<T>({
  /// Context below the target navigator.
  required BuildContext context,

  /// Builds the sheet content.
  required WidgetBuilder builder,

  /// Sheet colour. Defaults to surface.
  Color? backgroundColor,

  /// Tint over the page.
  Color barrierColor = const Color(0x80101424),

  /// Radius of the top corners.
  double radius = 30,

  /// Spring for opening and recoil. Defaults to [MotionSprings.snappy].
  SpringDescription? spring,

  /// Whether to cover nested navigators as well.
  bool useRootNavigator = true,
}) => Navigator.of(context, rootNavigator: useRootNavigator).push(
  _ElasticSheetRoute<T>(
    builder: builder,
    background: backgroundColor,
    barrier: barrierColor,
    radius: radius,
    spring: spring ?? MotionSprings.snappy,
    reduced: Motion.reduced(context),
    label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  ),
);

class _ElasticSheetRoute<T> extends PopupRoute<T> {
  _ElasticSheetRoute({
    required this.builder,
    required this.background,
    required this.barrier,
    required this.radius,
    required this.spring,
    required this.reduced,
    required this.label,
  });

  final WidgetBuilder builder;
  final Color? background;
  final Color barrier;
  final double radius;
  final SpringDescription spring;
  final bool reduced;
  final String label;

  @override
  Color? get barrierColor => barrier;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => label;
  @override
  Duration get transitionDuration =>
      Duration(milliseconds: reduced ? 120 : 340);
  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: reduced ? 120 : 260);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _ElasticSheet(route: this);
}

class _ElasticSheet extends StatefulWidget {
  const _ElasticSheet({required this.route});

  final _ElasticSheetRoute<dynamic> route;

  @override
  State<_ElasticSheet> createState() => _ElasticSheetState();
}

class _ElasticSheetState extends State<_ElasticSheet>
    with SingleTickerProviderStateMixin {
  /// Displacement from rest in sheet heights. Positive is down.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
    value: widget.route.reduced ? 0 : 1,
  );
  final GlobalKey _key = GlobalKey();
  bool _leaving = false;

  double get _height =>
      (_key.currentContext?.findRenderObject() as RenderBox?)?.size.height ??
      400;

  @override
  void initState() {
    super.initState();
    widget.route.animation!.addStatusListener(_onRoute);
    if (!widget.route.reduced) _springTo(0, 0);
  }

  void _onRoute(AnimationStatus status) {
    // Covers barrier taps and the system back gesture.
    if (status == AnimationStatus.reverse && !_leaving) _leave(0);
  }

  void _springTo(double target, double velocity) => _offset.animateWith(
    SpringSimulation(
      widget.route.spring,
      _offset.value,
      target,
      velocity,
      snapToEnd: true,
    ),
  );

  void _leave(double velocity) {
    _leaving = true;
    if (!widget.route.reduced) {
      _offset.animateWith(
        SpringSimulation(MotionSprings.smooth, _offset.value, 1.05, velocity),
      );
    }
  }

  void _update(DragUpdateDetails d) {
    if (_leaving) return;
    final delta = d.primaryDelta! / _height;
    // Past the top each pixel counts for less, like pulling on rubber.
    final over = math.max(0, -_offset.value);
    _offset.value += delta < 0 && _offset.value <= 0
        ? delta * 0.45 * math.exp(-over * 9)
        : delta;
  }

  void _end(DragEndDetails d) {
    if (_leaving) return;
    final v = d.primaryVelocity! / _height;
    if (v > 1.6 || (_offset.value > 0.4 && v > -0.5)) {
      _leave(v);
      Navigator.of(context).pop();
    } else {
      _springTo(0, v);
    }
  }

  @override
  void dispose() {
    widget.route.animation!.removeStatusListener(_onRoute);
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sheet = Material(
      key: _key,
      color: widget.route.background ?? scheme.surface,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(widget.route.radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 28,
              child: Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
            Flexible(child: Builder(builder: widget.route.builder)),
          ],
        ),
      ),
    );
    final body = GestureDetector(
      onVerticalDragStart: (_) => _offset.stop(),
      onVerticalDragUpdate: _update,
      onVerticalDragEnd: _end,
      child: sheet,
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: widget.route.reduced
          ? FadeTransition(opacity: widget.route.animation!, child: body)
          : AnimatedBuilder(
              animation: _offset,
              child: body,
              builder: (context, child) {
                final y = _offset.value;
                // Above rest the sheet stretches instead of leaving a gap.
                return FractionalTranslation(
                  translation: Offset(0, math.max(0, y)),
                  child: Transform.scale(
                    scaleY: 1 + math.max(0, -y),
                    scaleX: 1 - math.max(0, -y) * 0.12,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                );
              },
            ),
    );
  }
}
