import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Builds a side of a [ContainerMorph]. Call [toggle] to open or close.
typedef MorphBuilder = Widget Function(
  BuildContext context,
  VoidCallback toggle,
);

/// A card that becomes the page it links to.
///
/// The container's bounds, radius and colour are animated as one surface while
/// the two contents cross-fade inside it.
class ContainerMorph extends StatefulWidget {
  /// Creates a container transform.
  const ContainerMorph({
    super.key,
    required this.closedBuilder,
    required this.openBuilder,
    this.closedColor,
    this.openColor,
    this.closedRadius = 20,
    this.duration = const Duration(milliseconds: 520),
    this.scrimColor = const Color(0x66000000),
  });

  /// Builds the card.
  final MorphBuilder closedBuilder;

  /// Builds the page.
  final MorphBuilder openBuilder;

  /// Card colour. Defaults to the surface container colour.
  final Color? closedColor;

  /// Page colour. Defaults to surface.
  final Color? openColor;

  /// Card corner radius.
  final double closedRadius;

  /// Length of the transform.
  final Duration duration;

  /// Colour that dims the page behind.
  final Color scrimColor;

  @override
  State<ContainerMorph> createState() => _ContainerMorphState();
}

class _ContainerMorphState extends State<ContainerMorph> {
  bool _hidden = false;

  Future<void> _open() async {
    final scheme = Theme.of(context).colorScheme;
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final route = _MorphRoute(
      origin: box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
      closed: widget.closedBuilder(context, () {}),
      openBuilder: widget.openBuilder,
      colors: ColorTween(
        begin: widget.closedColor ?? scheme.surfaceContainerHigh,
        end: widget.openColor ?? scheme.surface,
      ),
      radius: widget.closedRadius,
      scrim: widget.scrimColor,
      duration: Motion.duration(context, widget.duration),
    );
    setState(() => _hidden = true);
    unawaited(navigator.push(route));
    await route.completed;
    if (mounted) setState(() => _hidden = false);
  }

  @override
  Widget build(BuildContext context) => Visibility.maintain(
    visible: !_hidden,
    child: Material(
      color:
          widget.closedColor ??
          Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(widget.closedRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: _open, child: widget.closedBuilder(context, _open)),
    ),
  );
}

class _MorphRoute extends PageRoute<void> {
  _MorphRoute({
    required this.origin,
    required this.closed,
    required this.openBuilder,
    required this.colors,
    required this.radius,
    required this.scrim,
    required this.duration,
  });

  final Rect origin;
  final Widget closed;
  final MorphBuilder openBuilder;
  final ColorTween colors;
  final double radius;
  final Color scrim;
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
  Duration get reverseTransitionDuration => duration * 0.85;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final page = openBuilder(context, () => Navigator.of(context).maybePop());
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final raw = animation.value;
          final t = MotionCurves.move.transform(raw);
          final rect = Rect.lerp(origin, Offset.zero & box.biggest, t)!;
          // The page fades in over the card, so the surface is never blank.
          final fadeIn = const Interval(0.12, 0.55).transform(raw);
          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: scrim.withValues(alpha: scrim.a * raw),
                ),
              ),
              Positioned.fromRect(
                rect: rect,
                child: Material(
                  color: colors.transform(t),
                  borderRadius: BorderRadius.circular(radius * (1 - t)),
                  clipBehavior: Clip.antiAlias,
                  // The route animates the shape; Material must not lag behind.
                  animationDuration: Duration.zero,
                  elevation: raw > 0 && raw < 1 ? 8 : 0,
                  child: Stack(
                    children: [
                      if (fadeIn < 1)
                        _fitted(origin.size, rect.width, 1, closed),
                      _fitted(box.biggest, rect.width, fadeIn, page),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Lays content out at its final size and scales it to the moving container,
  /// so text never re-wraps mid-transition.
  Widget _fitted(Size size, double width, double opacity, Widget child) =>
      Positioned.fill(
        child: Opacity(
          opacity: opacity,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            child: Transform.scale(
              alignment: Alignment.topLeft,
              scale: width / size.width,
              child: child,
            ),
          ),
        ),
      );
}
