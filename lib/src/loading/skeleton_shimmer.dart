import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Placeholder content lit by one light that sweeps across the whole group.
///
/// When [loading] turns false the skeleton dissolves into [child] in place.
class SkeletonShimmer extends StatefulWidget {
  /// Creates a skeleton group.
  const SkeletonShimmer({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.child,
    this.baseColor,
    this.highlightColor,
    this.period = const Duration(milliseconds: 1500),
    this.angle = 0.35,
    this.crossFade = const Duration(milliseconds: 480),
  });

  /// Whether the placeholder is showing.
  final bool loading;

  /// Placeholder, usually built from [SkeletonBox]es.
  final Widget skeleton;

  /// Loaded content.
  final Widget child;

  /// Placeholder colour.
  final Color? baseColor;

  /// Colour of the passing light.
  final Color? highlightColor;

  /// Time for one sweep.
  final Duration period;

  /// Slant of the light, from 0 (vertical) to 1.
  final double angle;

  /// Time to dissolve into the content.
  final Duration crossFade;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.loading) Motion.loop(context, _controller);
  }

  @override
  void didUpdateWidget(SkeletonShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller
        ..stop()
        ..duration = widget.period;
    }
    // No ticker runs once the content is on screen.
    widget.loading ? Motion.loop(context, _controller) : _controller.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = widget.baseColor ?? scheme.onSurface.withValues(alpha: 0.1);
    final light =
        widget.highlightColor ?? scheme.onSurface.withValues(alpha: 0.035);
    return AnimatedSwitcher(
      duration: Motion.duration(context, widget.crossFade),
      switchInCurve: const Interval(0.25, 1, curve: Curves.easeOut),
      switchOutCurve: const Interval(0.4, 1),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child.key == const ValueKey(true)
            ? child
            : ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1).animate(animation),
                child: child,
              ),
      ),
      child: KeyedSubtree(
        key: ValueKey(widget.loading),
        child: !widget.loading
            ? widget.child
            : Semantics(
                label: 'Loading',
                liveRegion: true,
                child: ExcludeSemantics(
                  child: AnimatedBuilder(
                    animation: _controller,
                    child: widget.skeleton,
                    builder: (context, child) => ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (rect) {
                        final x = -2 + 4 * _controller.value;
                        return LinearGradient(
                          begin: Alignment(x - 0.8, -widget.angle),
                          end: Alignment(x + 0.8, widget.angle),
                          colors: [base, light, base],
                        ).createShader(rect);
                      },
                      child: child,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// A single placeholder shape for [SkeletonShimmer].
class SkeletonBox extends StatelessWidget {
  /// Creates a rounded rectangle.
  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 14,
    this.radius = 7,
  });

  /// Creates a circle, for avatars.
  const SkeletonBox.circle(double diameter, {super.key})
    : width = diameter,
      height = diameter,
      radius = diameter / 2;

  /// Width. Expands by default.
  final double width;

  /// Height.
  final double height;

  /// Corner radius.
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      // Any opaque colour works; the shimmer replaces it.
      color: const Color(0xFF000000),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
