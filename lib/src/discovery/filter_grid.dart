import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A grid that sorts itself out in front of you: what no longer fits the filter
/// shrinks away and the rest slides together.
class FilterGrid extends StatefulWidget {
  /// Creates a grid.
  const FilterGrid({
    super.key,
    required this.itemCount,
    required this.shown,
    required this.itemBuilder,
    this.columns = 3,
    this.aspectRatio = 0.68,
    this.gap = 12,
    this.spring,
  }) : assert(columns > 0);

  /// Number of items there are in all.
  final int itemCount;

  /// Indexes of the items to show, in display order.
  final List<int> shown;

  /// Builds an item.
  final IndexedWidgetBuilder itemBuilder;

  /// Number of columns.
  final int columns;

  /// Width of an item divided by its height.
  final double aspectRatio;

  /// Space between items.
  final double gap;

  /// Spring to use. Defaults to [MotionSprings.smooth].
  final SpringDescription? spring;

  @override
  State<FilterGrid> createState() => _FilterGridState();
}

class _FilterGridState extends State<FilterGrid> {
  // Last place of each item, so hidden ones shrink where they stood.
  final Map<int, int> _slot = {};
  // Hidden for good; they come back in a new place instead of flying there.
  final Set<int> _gone = {};
  final Map<int, int> _life = {};

  @override
  void initState() {
    super.initState();
    _assign();
    for (var i = 0; i < widget.itemCount; i++) {
      if (!_slot.containsKey(i)) _gone.add(i);
    }
  }

  @override
  void didUpdateWidget(FilterGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _assign();
  }

  void _assign() {
    for (final (slot, item) in widget.shown.indexed) {
      _slot[item] = slot;
      if (_gone.remove(item)) _life[item] = (_life[item] ?? 0) + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final spring = widget.spring ?? MotionSprings.smooth;
    final shown = widget.shown.toSet();
    return LayoutBuilder(
      builder: (context, box) {
        final n = widget.columns;
        final w = (box.maxWidth - widget.gap * (n - 1)) / n;
        final h = w / widget.aspectRatio;
        final rows = (widget.shown.length / n).ceil();
        final height = math.max(0.0, rows * (h + widget.gap) - widget.gap);
        return SpringBuilder(
          value: height,
          spring: spring,
          builder: (context, height, child) =>
              SizedBox(height: math.max(0, height), child: child),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < widget.itemCount; i++)
                if (shown.contains(i) || !_gone.contains(i))
                  _tile(
                    i,
                    shown.contains(i),
                    Offset(
                      (_slot[i] ?? 0) % n * (w + widget.gap),
                      (_slot[i] ?? 0) ~/ n * (h + widget.gap),
                    ),
                    Size(w, h),
                    spring,
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(
    int item,
    bool shown,
    Offset at,
    Size size,
    SpringDescription spring,
  ) {
    final life = _life[item] ?? 0;
    return Positioned(
      key: ValueKey((item, life)),
      left: 0,
      top: 0,
      width: size.width,
      height: size.height,
      child: SpringOffsetBuilder(
        value: at,
        spring: spring,
        builder: (context, at, child) =>
            Transform.translate(offset: at, child: child),
        child: SpringBuilder(
          value: shown ? 1 : 0,
          from: life > 0 ? 0 : null,
          spring: shown ? MotionSprings.snappy : MotionSprings.smooth,
          onSettled: () {
            if (!widget.shown.contains(item) && mounted) {
              setState(() => _gone.add(item));
            }
          },
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.scale(
              scale: math.max(0, 0.6 + 0.4 * t),
              child: child,
            ),
          ),
          child: IgnorePointer(
            ignoring: !shown,
            child: ExcludeSemantics(
              excluding: !shown,
              child: widget.itemBuilder(context, item),
            ),
          ),
        ),
      ),
    );
  }
}
