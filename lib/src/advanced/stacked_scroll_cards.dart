import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Scrolling cards that pin at the top and stack as the next one arrives.
class StackedScrollCards extends StatefulWidget {
  /// Creates a stacking list.
  const StackedScrollCards({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.itemExtent,
    this.controller,
    this.padding = const EdgeInsets.all(16),
    this.gap = 14,
    this.peek = 12,
    this.scaleStep = 0.055,
    this.maxStacked = 3,
    this.radius = 24,
  });

  /// Number of cards.
  final int itemCount;

  /// Builds a card.
  final IndexedWidgetBuilder itemBuilder;

  /// Height of every card.
  final double itemExtent;

  /// Scroll controller. One is created when omitted.
  final ScrollController? controller;

  /// Padding around the list.
  final EdgeInsets padding;

  /// Space between unstacked cards.
  final double gap;

  /// How much of each buried card stays visible above the next.
  final double peek;

  /// Scale lost per card stacked on top.
  final double scaleStep;

  /// Cards kept visible in the pile.
  final int maxStacked;

  /// Corner radius used to clip and shade cards.
  final double radius;

  @override
  State<StackedScrollCards> createState() => _StackedScrollCardsState();
}

class _StackedScrollCardsState extends State<StackedScrollCards> {
  ScrollController? _own;

  ScrollController get _scroll =>
      widget.controller ?? (_own ??= ScrollController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.itemExtent + widget.gap;
    if (Motion.reduced(context)) {
      return ListView.separated(
        controller: _scroll,
        padding: widget.padding,
        itemCount: widget.itemCount,
        separatorBuilder: (_, _) => SizedBox(height: widget.gap),
        itemBuilder: (context, i) => SizedBox(
          height: widget.itemExtent,
          child: widget.itemBuilder(context, i),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        // Enough tail for the last card to reach the pile.
        final rest = math.max(
          0.0,
          box.maxHeight - widget.padding.vertical - widget.itemExtent,
        );
        final content =
            step * (widget.itemCount - 1) + widget.itemExtent + rest;
        return SingleChildScrollView(
          controller: _scroll,
          padding: widget.padding,
          child: SizedBox(
            height: content,
            child: AnimatedBuilder(
              animation: _scroll,
              builder: (context, _) {
                final offset = _scroll.hasClients
                    ? math.max(0.0, _scroll.offset)
                    : 0.0;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < widget.itemCount; i++)
                      if (_visible(i, offset, step, box.maxHeight))
                        _card(context, i, offset, step),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Cards resting on top of card [i], as a continuous number.
  double _depth(int i, double offset, double step) =>
      math.max(0, offset / step - i);

  bool _visible(int i, double offset, double step, double viewport) =>
      _depth(i, offset, step) < widget.maxStacked + 1 &&
      i * step < offset + viewport + step;

  Widget _card(BuildContext context, int i, double offset, double step) {
    final depth = _depth(i, offset, step);
    final natural = i * step;
    // Pinned cards ride along with the scroll, then sink by [peek] per level.
    final top = depth > 0 ? offset : natural;
    final lift = widget.peek * math.min(depth, widget.maxStacked.toDouble());
    final fade = (widget.maxStacked + 1 - depth).clamp(0.0, 1.0);
    return Positioned(
      key: ValueKey(i),
      left: 0,
      right: 0,
      top: top + widget.peek * widget.maxStacked * 0.5 - lift * 0.5,
      height: widget.itemExtent,
      child: Opacity(
        opacity: fade,
        child: Transform.scale(
          scale: 1 - widget.scaleStep * depth,
          alignment: Alignment.topCenter,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Color.fromRGBO(0, 0, 0, (0.13 * depth).clamp(0, 0.4)),
              borderRadius: BorderRadius.circular(widget.radius),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.radius),
              child: RepaintBoundary(child: widget.itemBuilder(context, i)),
            ),
          ),
        ),
      ),
    );
  }
}
