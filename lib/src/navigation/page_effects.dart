import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Visual treatment applied by [EffectPageView].
enum PageEffect {
  /// Pages are faces of a rotating cube.
  cube,

  /// The current page sinks back as the next slides over it.
  depth,

  /// Pages tilt away like a rack of records.
  carousel,
}

/// A [PageView] whose pages move in three dimensions as they are dragged.
class EffectPageView extends StatefulWidget {
  /// Creates a page view with an [effect].
  const EffectPageView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.effect = PageEffect.cube,
    this.controller,
    this.onPageChanged,
    this.perspective = 0.0012,
    this.cubeAngle = math.pi / 2,
  });

  /// Number of pages.
  final int itemCount;

  /// Builds a page.
  final IndexedWidgetBuilder itemBuilder;

  /// Transformation style.
  final PageEffect effect;

  /// Page controller. One is created when omitted.
  final PageController? controller;

  /// Called when the centred page changes.
  final ValueChanged<int>? onPageChanged;

  /// Strength of the perspective.
  final double perspective;

  /// Angle between neighbouring cube faces.
  final double cubeAngle;

  @override
  State<EffectPageView> createState() => _EffectPageViewState();
}

class _EffectPageViewState extends State<EffectPageView> {
  PageController? _own;

  PageController get _controller {
    if (widget.controller != null) return widget.controller!;
    return _own ??= PageController(
      viewportFraction: widget.effect == PageEffect.carousel ? 0.68 : 1,
    );
  }

  @override
  void didUpdateWidget(EffectPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.effect != widget.effect && widget.controller == null) {
      final old = _own;
      _own = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return PageView.builder(
      key: ValueKey(widget.effect),
      controller: controller,
      itemCount: widget.itemCount,
      onPageChanged: widget.onPageChanged,
      clipBehavior: Clip.hardEdge,
      itemBuilder: (context, index) => AnimatedBuilder(
        animation: controller,
        child: RepaintBoundary(child: widget.itemBuilder(context, index)),
        builder: (context, child) {
          if (Motion.reduced(context)) return child!;
          final page = controller.position.hasContentDimensions
              ? controller.page ?? 0
              : controller.initialPage.toDouble();
          return _transform(context, (index - page).clamp(-1.5, 1.5), child!);
        },
      ),
    );
  }

  Widget _transform(BuildContext context, double d, Widget child) {
    final base = Matrix4.identity()..setEntry(3, 2, widget.perspective);
    switch (widget.effect) {
      case PageEffect.cube:
        final shade = d.abs().clamp(0.0, 1.0);
        return Transform(
          alignment: d <= 0 ? Alignment.centerRight : Alignment.centerLeft,
          transform: base..rotateY(widget.cubeAngle * d),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Color.fromRGBO(0, 0, 0, 0.45 * shade),
            ),
            child: child,
          ),
        );
      case PageEffect.depth:
        if (d >= 0) return child;
        return LayoutBuilder(
          builder: (context, box) => Transform.translate(
            offset: Offset(-box.maxWidth * d, 0),
            child: Transform.scale(
              scale: 1 + 0.22 * d.clamp(-1, 0),
              child: Opacity(opacity: (1 + d).clamp(0, 1), child: child),
            ),
          ),
        );
      case PageEffect.carousel:
        return Transform(
          alignment: Alignment.center,
          transform: base
            ..rotateY(-0.7 * d.clamp(-1, 1))
            ..scaleByDouble(1 - 0.12 * d.abs(), 1 - 0.12 * d.abs(), 1, 1),
          child: Opacity(
            opacity: (1 - d.abs() * 0.4).clamp(0, 1),
            child: child,
          ),
        );
    }
  }
}
