import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A destination in a navigation component.
class MorphingBarItem {
  /// Creates a destination.
  const MorphingBarItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// Icon at rest.
  final IconData icon;

  /// Icon while selected. Defaults to [icon].
  final IconData? selectedIcon;

  /// Destination name, shown while selected.
  final String label;
}

/// Bottom bar whose pill stretches between destinations.
///
/// Leading and trailing edges run on different springs. That difference is
/// what makes the pill stretch in the direction it is travelling.
class MorphingBottomBar extends StatelessWidget {
  /// Creates a morphing bottom bar.
  const MorphingBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
    this.height = 64,
    this.backgroundColor,
    this.pillColor,
    this.selectedColor,
    this.unselectedColor,
    this.radius = 24,
    this.padding = 8,
    this.selectedFlex = 2.1,
  });

  /// Destinations in order.
  final List<MorphingBarItem> items;

  /// Selected index.
  final int currentIndex;

  /// Called with the tapped index.
  final ValueChanged<int> onChanged;

  /// Bar height.
  final double height;

  /// Bar colour. Defaults to the surface container colour.
  final Color? backgroundColor;

  /// Pill colour. Defaults to primary.
  final Color? pillColor;

  /// Colour of the selected icon and label. Defaults to on-primary.
  final Color? selectedColor;

  /// Colour of the other icons.
  final Color? unselectedColor;

  /// Bar corner radius.
  final double radius;

  /// Space between bar edge and pill.
  final double padding;

  /// Width of the selected slot relative to the others.
  final double selectedFlex;

  static final _lead = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 300),
    bounce: 0.12,
  );
  static final _trail = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 520),
    bounce: 0.2,
  );

  @override
  Widget build(BuildContext context) {
    assert(items.length > 1);
    final scheme = Theme.of(context).colorScheme;
    final on = selectedColor ?? scheme.onPrimary;
    final off = unselectedColor ?? scheme.onSurfaceVariant;
    return Container(
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / (items.length - 1 + selectedFlex);
          double leftOf(int i) =>
              i * unit + (i > currentIndex ? (selectedFlex - 1) * unit : 0);
          final left = leftOf(currentIndex);
          final right = box.maxWidth - left - unit * selectedFlex;
          return _DirectionalPill(
            left: left,
            right: right,
            lead: _lead,
            trail: _trail,
            decoration: BoxDecoration(
              color: pillColor ?? scheme.primary,
              borderRadius: BorderRadius.circular(radius - padding),
            ),
            children: [
              for (final (i, item) in items.indexed)
                SpringBuilder(
                  key: ValueKey(i),
                  value: leftOf(i),
                  spring: MotionSprings.snappy,
                  builder: (context, x, child) => Positioned(
                    left: x,
                    top: 0,
                    bottom: 0,
                    width: i == currentIndex ? unit * selectedFlex : unit,
                    child: child!,
                  ),
                  child: _Destination(
                    item: item,
                    selected: i == currentIndex,
                    on: on,
                    off: off,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Positions a pill by its two edges, giving the edge that leads the current
/// move the stiffer spring.
class _DirectionalPill extends StatefulWidget {
  const _DirectionalPill({
    required this.left,
    required this.right,
    required this.lead,
    required this.trail,
    required this.decoration,
    required this.children,
  });

  final double left;
  final double right;
  final SpringDescription lead;
  final SpringDescription trail;
  final BoxDecoration decoration;
  final List<Widget> children;

  @override
  State<_DirectionalPill> createState() => _DirectionalPillState();
}

class _DirectionalPillState extends State<_DirectionalPill> {
  bool _toRight = true;

  @override
  void didUpdateWidget(_DirectionalPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.left != widget.left) _toRight = widget.left > oldWidget.left;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      SpringBuilder(
        value: widget.left,
        spring: _toRight ? widget.trail : widget.lead,
        builder: (context, left, child) => SpringBuilder(
          value: widget.right,
          spring: _toRight ? widget.lead : widget.trail,
          child: child,
          builder: (context, right, child) => Positioned(
            left: left,
            right: right,
            top: 0,
            bottom: 0,
            child: child!,
          ),
        ),
        child: DecoratedBox(decoration: widget.decoration),
      ),
      ...widget.children,
    ],
  );
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.item,
    required this.selected,
    required this.on,
    required this.off,
    required this.onTap,
  });

  final MorphingBarItem item;
  final bool selected;
  final Color on;
  final Color off;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = Motion.duration(context, const Duration(milliseconds: 320));
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRect(
          child: OverflowBox(
            minWidth: 0,
            maxWidth: double.infinity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: selected ? on : off),
                  duration: time,
                  builder: (context, color, _) => AnimatedScale(
                    duration: time,
                    curve: const SpringCurve(damping: 0.5),
                    scale: selected ? 1 : 0.92,
                    child: Icon(
                      selected ? item.selectedIcon ?? item.icon : item.icon,
                      color: color,
                      size: 24,
                    ),
                  ),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: selected ? 1 : 0),
                  duration: time,
                  curve: MotionCurves.move,
                  builder: (context, t, child) => ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: t,
                      child: Opacity(opacity: t * t, child: child),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      item.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: on,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
