import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../core/motion.dart';

/// Press and hold a message, slide to a reaction, let go.
class ReactionPicker extends StatefulWidget {
  /// Creates a picker around a message.
  const ReactionPicker({
    super.key,
    required this.child,
    required this.reactions,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.itemSize = 44,
    this.magnification = 0.5,
    this.badgeSize = 28,
    this.color,
    this.alignRight = false,
    this.duration = const Duration(milliseconds: 520),
  });

  /// The message being reacted to.
  final Widget child;

  /// Artwork of each reaction.
  final List<Widget> reactions;

  /// Accessibility name of each reaction.
  final List<String> labels;

  /// Chosen reaction, or null.
  final int? selected;

  /// Called with the choice, or null when the current one is picked again.
  final ValueChanged<int?> onSelected;

  /// Size of a reaction in the bar.
  final double itemSize;

  /// Extra size of the reaction under the finger.
  final double magnification;

  /// Size of the chosen reaction on the message.
  final double badgeSize;

  /// Bar colour. Defaults to surface.
  final Color? color;

  /// Whether the bar lines up with the right edge of the message.
  final bool alignRight;

  /// Time for the bar to open.
  final Duration duration;

  @override
  State<ReactionPicker> createState() => _ReactionPickerState();
}

class _ReactionPickerState extends State<ReactionPicker>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final GlobalKey _bar = GlobalKey();
  late final AnimationController _open =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.4,
      )..addStatusListener((s) {
        if (s.isDismissed && _portal.isShowing) _portal.hide();
      });
  int? _hover;
  bool _choosing = false;

  void _show() {
    _portal.show();
    setState(() {
      _choosing = true;
      _hover = null;
    });
    Motion.drive(context, _open, 1);
  }

  void _hide() {
    setState(() => _choosing = false);
    Motion.drive(context, _open, 0);
  }

  void _track(Offset global) {
    final box = _bar.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final p = box.globalToLocal(global);
    final i = ((p.dx - 6) / widget.itemSize).floor();
    // Forgiving vertically: the finger covers what it is pointing at.
    final near = p.dy > -60 && p.dy < box.size.height + 70;
    final next = near && i >= 0 && i < widget.reactions.length ? i : null;
    if (next != _hover) setState(() => _hover = next);
  }

  void _pick(int i) {
    widget.onSelected(widget.selected == i ? null : i);
    _hide();
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.reactions.length == widget.labels.length,
      'One label per reaction',
    );
    final scheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _hide,
            ),
          ),
          CompositedTransformFollower(
            link: _link,
            targetAnchor: widget.alignRight
                ? Alignment.topRight
                : Alignment.topLeft,
            followerAnchor: widget.alignRight
                ? Alignment.bottomRight
                : Alignment.bottomLeft,
            offset: const Offset(0, -10),
            child: Align(
              alignment: widget.alignRight
                  ? Alignment.bottomRight
                  : Alignment.bottomLeft,
              child: _buildBar(scheme),
            ),
          ),
        ],
      ),
      child: CompositedTransformTarget(
        link: _link,
        child: Semantics(
          customSemanticsActions: {
            for (final (i, label) in widget.labels.indexed)
              CustomSemanticsAction(label: 'React with $label'): () =>
                  widget.onSelected(selected == i ? null : i),
          },
          child: GestureDetector(
            onLongPressStart: (_) => _show(),
            onLongPressMoveUpdate: (d) => _track(d.globalPosition),
            onLongPressEnd: (_) {
              final hover = _hover;
              // Lifting without choosing leaves the bar open for a tap.
              if (hover != null) _pick(hover);
            },
            child: AnimatedBuilder(
              animation: _open,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  widget.child,
                  Positioned(
                    right: widget.alignRight ? null : -6,
                    left: widget.alignRight ? -6 : null,
                    bottom: -widget.badgeSize * 0.5,
                    child: SpringBuilder(
                      value: selected == null ? 0 : 1,
                      spring: MotionSprings.elastic,
                      builder: (context, t, _) => IgnorePointer(
                        child: Transform.translate(
                          // Drops out of the bar onto the message.
                          offset: Offset(0, -46 * (1 - t)),
                          child: Transform.scale(
                            scale: math.max(0, t),
                            child: Container(
                              width: widget.badgeSize,
                              height: widget.badgeSize,
                              padding: EdgeInsets.all(widget.badgeSize * 0.1),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: widget.color ?? scheme.surface,
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x24000000),
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: selected == null
                                  ? null
                                  : widget.reactions[selected],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              builder: (context, child) => Transform.scale(
                scale:
                    1 +
                    0.03 *
                        MotionCurves.move.transform(
                          math.min(1, _open.value * 2),
                        ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBar(ColorScheme scheme) => AnimatedBuilder(
    animation: _open,
    builder: (context, _) {
      final t = _open.value;
      final grow = const Interval(
        0,
        0.55,
        curve: MotionCurves.enter,
      ).transform(t);
      final n = widget.reactions.length;
      final full = widget.itemSize * n + 12;
      return IgnorePointer(
        ignoring: !_choosing,
        child: Opacity(
          opacity: math.min(1, t * 5),
          child: SizedBox(
            key: _bar,
            width: full,
            height: widget.itemSize + 12,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Align(
                  alignment: widget.alignRight
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: math.max(widget.itemSize + 12, full * grow),
                    height: widget.itemSize + 12,
                    decoration: BoxDecoration(
                      color: widget.color ?? scheme.surface,
                      borderRadius: BorderRadius.circular(
                        widget.itemSize / 2 + 6,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2E000000),
                          blurRadius: 22,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                  ),
                ),
                for (var i = 0; i < n; i++)
                  Positioned(
                    left: 6 + widget.itemSize * i,
                    top: 6,
                    child: _item(
                      i,
                      const SpringCurve(damping: 0.5).transform(
                        Interval(
                          0.12 + 0.34 * (widget.alignRight ? n - 1 - i : i) / n,
                          0.66 + 0.34 * (widget.alignRight ? n - 1 - i : i) / n,
                        ).transform(t),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _item(int i, double pop) {
    final hover = _hover == i;
    return Semantics(
      button: true,
      label: widget.labels[i],
      selected: widget.selected == i,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: false,
        onTap: () => _pick(i),
        child: SizedBox.square(
          dimension: widget.itemSize,
          child: SpringBuilder(
            value: hover ? 1 : 0,
            spring: MotionSprings.snappy,
            child: Padding(
              padding: EdgeInsets.all(widget.itemSize * 0.11),
              child: widget.reactions[i],
            ),
            builder: (context, h, child) => Transform.translate(
              offset: Offset(0, -widget.itemSize * 0.62 * h),
              child: Transform.scale(
                scale: math.max(0, pop) * (1 + widget.magnification * h),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
