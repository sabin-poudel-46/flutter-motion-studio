import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// A drawer revealed by swinging the page back into the screen.
class PerspectiveDrawer extends StatefulWidget {
  /// Creates a perspective drawer.
  const PerspectiveDrawer({
    super.key,
    required this.isOpen,
    required this.onChanged,
    required this.menuItems,
    required this.child,
    this.backgroundColor = const Color(0xFF1E2A5A),
    this.slide = 0.62,
    this.scale = 0.8,
    this.angle = 0.42,
    this.pageRadius = 28,
    this.menuPadding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    this.edgeWidth = 48,
  });

  /// Whether the drawer is open.
  final bool isOpen;

  /// Called when a gesture opens or closes the drawer.
  final ValueChanged<bool> onChanged;

  /// Rows of the menu. They arrive one after another.
  final List<Widget> menuItems;

  /// The page.
  final Widget child;

  /// Colour behind the page.
  final Color backgroundColor;

  /// How far the page moves, as a fraction of its width.
  final double slide;

  /// Page scale while open.
  final double scale;

  /// Page rotation in radians while open.
  final double angle;

  /// Page corner radius while open.
  final double pageRadius;

  /// Padding around the menu.
  final EdgeInsets menuPadding;

  /// Width of the edge that accepts an opening drag.
  final double edgeWidth;

  @override
  State<PerspectiveDrawer> createState() => _PerspectiveDrawerState();
}

class _PerspectiveDrawerState extends State<PerspectiveDrawer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.isOpen ? 1 : 0,
  );
  double _width = 1;
  bool _tracking = false;

  @override
  void didUpdateWidget(PerspectiveDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOpen != widget.isOpen) _settle(widget.isOpen, 0);
  }

  void _settle(bool open, double velocity) {
    final target = open ? 1.0 : 0.0;
    if (Motion.reduced(context)) {
      _controller.value = target;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        MotionSprings.snappy,
        _controller.value,
        target,
        velocity == 0 ? _controller.velocity : velocity,
        snapToEnd: true,
      ),
    );
  }

  void _start(DragStartDetails d) {
    _tracking = widget.isOpen || d.localPosition.dx < widget.edgeWidth;
    if (_tracking) _controller.stop();
  }

  void _update(DragUpdateDetails d) {
    if (!_tracking) return;
    final next = _controller.value + d.primaryDelta! / (_width * widget.slide);
    _controller.value = next.clamp(0, 1.08);
  }

  void _end(DragEndDetails d) {
    if (!_tracking) return;
    _tracking = false;
    final v = d.primaryVelocity! / (_width * widget.slide);
    final open = v.abs() > 1.2 ? v > 0 : _controller.value > 0.5;
    _settle(open, v);
    if (open != widget.isOpen) widget.onChanged(open);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _width = box.maxWidth;
      return GestureDetector(
        onHorizontalDragStart: _start,
        onHorizontalDragUpdate: _update,
        onHorizontalDragEnd: _end,
        child: ColoredBox(
          color: widget.backgroundColor,
          child: AnimatedBuilder(
            animation: _controller,
            child: RepaintBoundary(child: widget.child),
            builder: (context, page) {
              final t = _controller.value;
              return Stack(
                fit: StackFit.expand,
                children: [
                  _buildMenu(t),
                  Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0011)
                      ..translateByDouble(_width * widget.slide * t, 0, 0, 1)
                      ..rotateY(-widget.angle * t)
                      ..scaleByDouble(
                        1 + (widget.scale - 1) * t,
                        1 + (widget.scale - 1) * t,
                        1,
                        1,
                      ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.isOpen
                          ? () => widget.onChanged(false)
                          : null,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            math.max(0, widget.pageRadius * t),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color.fromRGBO(
                                0,
                                0,
                                0,
                                0.3 * t.clamp(0, 1),
                              ),
                              blurRadius: 40,
                              offset: const Offset(-8, 12),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            math.max(0, widget.pageRadius * t),
                          ),
                          child: AbsorbPointer(
                            absorbing: widget.isOpen,
                            child: page,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  Widget _buildMenu(double t) {
    final count = widget.menuItems.length;
    return ExcludeSemantics(
      excluding: !widget.isOpen,
      child: ExcludeFocus(
        excluding: !widget.isOpen,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: _width * widget.slide,
            child: SingleChildScrollView(
              padding: widget.menuPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, item) in widget.menuItems.indexed)
                    () {
                      final begin = 0.15 + 0.35 * i / math.max(1, count);
                      final p = Interval(
                        begin,
                        begin + 0.5,
                        curve: Curves.easeOut,
                      ).transform(t.clamp(0, 1));
                      return Opacity(
                        opacity: p,
                        child: Transform.translate(
                          offset: Offset(-44 * (1 - p), 0),
                          child: item,
                        ),
                      );
                    }(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
