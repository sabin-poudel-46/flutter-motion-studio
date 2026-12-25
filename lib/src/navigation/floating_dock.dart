import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// An entry in a [FloatingDock].
class DockItem {
  /// Creates a dock entry.
  const DockItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  /// Icon.
  final IconData icon;

  /// Name, shown in the bubble while touched.
  final String label;

  /// Tile colour.
  final Color color;
}

/// A floating dock that swells under the finger or pointer.
///
/// Drag across it and release to choose, or hover with a mouse.
class FloatingDock extends StatefulWidget {
  /// Creates a dock.
  const FloatingDock({
    super.key,
    required this.items,
    required this.onSelected,
    this.selectedIndex,
    this.itemSize = 46,
    this.gap = 8,
    this.magnification = 0.65,
    this.reach = 1.35,
    this.backgroundColor,
  });

  /// Entries in order.
  final List<DockItem> items;

  /// Called with the released or tapped index.
  final ValueChanged<int> onSelected;

  /// Entry marked with a dot.
  final int? selectedIndex;

  /// Tile size at rest.
  final double itemSize;

  /// Space between tiles.
  final double gap;

  /// Extra scale directly under the finger.
  final double magnification;

  /// How many tiles away the effect is still felt.
  final double reach;

  /// Dock colour. Defaults to the surface colour.
  final Color? backgroundColor;

  @override
  State<FloatingDock> createState() => _FloatingDockState();
}

class _FloatingDockState extends State<FloatingDock> {
  double _touch = 0;
  bool _engaged = false;

  double get _slot => widget.itemSize + widget.gap;
  int get _hovered =>
      (_touch / _slot).floor().clamp(0, widget.items.length - 1);

  void _move(double dx) => setState(() {
    _touch = dx;
    _engaged = true;
  });

  void _release({required bool select}) {
    if (select) widget.onSelected(_hovered);
    setState(() => _engaged = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = Motion.reduced(context);
    return SpringBuilder(
      value: _engaged ? 1 : 0,
      spring: MotionSprings.snappy,
      builder: (context, engage, _) {
        final power = reduced ? 0.0 : engage.clamp(0.0, 1.2);
        double scaleOf(int i) {
          final d = ((i + 0.5) * _slot - _touch) / (_slot * widget.reach);
          return 1 + widget.magnification * math.exp(-d * d) * power;
        }

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: 10 - widget.gap / 2,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: widget.backgroundColor ?? scheme.surface,
            borderRadius: BorderRadius.circular(widget.itemSize * 0.46 + 8),
            boxShadow: const [
              BoxShadow(
                color: Color(0x26000000),
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: MouseRegion(
            onHover: (e) => _move(e.localPosition.dx),
            onExit: (_) => _release(select: false),
            child: GestureDetector(
              // Tiles carry the semantics.
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _move(d.localPosition.dx),
              onTapUp: (_) => _release(select: true),
              onTapCancel: () {},
              onHorizontalDragUpdate: (d) => _move(d.localPosition.dx),
              onHorizontalDragEnd: (_) => _release(select: true),
              onHorizontalDragCancel: () => _release(select: false),
              child: SizedBox(
                height: widget.itemSize,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, item) in widget.items.indexed)
                        _DockTile(
                          item: item,
                          size: widget.itemSize,
                          gap: widget.gap,
                          scale: scaleOf(i),
                          selected: i == widget.selectedIndex,
                          showLabel: _engaged && i == _hovered,
                          onTap: () => widget.onSelected(i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DockTile extends StatelessWidget {
  const _DockTile({
    required this.item,
    required this.size,
    required this.gap,
    required this.scale,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });

  final DockItem item;
  final double size;
  final double gap;
  final double scale;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Width grows more slowly than the tile, so neighbours make room without
    // the dock running off a small screen.
    final width = (size + gap) * (1 + (scale - 1) * 0.35);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: size,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: size * scale + 10,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 120),
                opacity: showLabel ? 1 : 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  curve: MotionCurves.enter,
                  scale: showLabel ? 1 : 0.8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.inverseSurface,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      item.label,
                      style: TextStyle(
                        color: scheme.onInverseSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.scale(
              scale: scale,
              alignment: Alignment.bottomCenter,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: item.color,
                  borderRadius: BorderRadius.circular(size * 0.3),
                ),
                child: Icon(item.icon, color: Colors.white, size: size * 0.5),
              ),
            ),
            Positioned(
              bottom: -7,
              child: AnimatedScale(
                duration: Motion.duration(
                  context,
                  const Duration(milliseconds: 380),
                ),
                curve: const SpringCurve(damping: 0.5),
                scale: selected ? 1 : 0,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurface,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
