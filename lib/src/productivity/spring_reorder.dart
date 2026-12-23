import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

import '../core/motion.dart';

/// A short list you reorder by holding a row. The others step aside on springs.
class SpringReorder extends StatefulWidget {
  /// Creates a reorderable list with rows of equal height.
  const SpringReorder({
    super.key,
    required this.order,
    required this.itemBuilder,
    required this.labels,
    required this.onReorder,
    this.itemHeight = 60,
    this.gap = 8,
    this.lift = 1.04,
    this.tilt = 0.025,
    this.radius = 16,
    this.color,
    this.spring,
  });

  /// Item ids in their current order.
  final List<int> order;

  /// Builds the row for an item id.
  final Widget Function(BuildContext context, int id) itemBuilder;

  /// Accessibility name of each item, by id.
  final Map<int, String> labels;

  /// Called with the new order when a row is dropped somewhere else.
  final ValueChanged<List<int>> onReorder;

  /// Height of a row.
  final double itemHeight;

  /// Space between rows.
  final double gap;

  /// Scale of the lifted row.
  final double lift;

  /// How far a lifted row leans with its speed, in radians.
  final double tilt;

  /// Corner radius of a row.
  final double radius;

  /// Row colour. Defaults to surface.
  final Color? color;

  /// Spring of rows stepping aside.
  final SpringDescription? spring;

  @override
  State<SpringReorder> createState() => _SpringReorderState();
}

class _SpringReorderState extends State<SpringReorder> {
  int? _held;
  int _top = -1;
  double _y = 0;
  double _lean = 0;
  late List<int> _order = [...widget.order];

  double get _pitch => widget.itemHeight + widget.gap;

  @override
  void didUpdateWidget(SpringReorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_held == null) _order = [...widget.order];
  }

  void _lift(int id) => setState(() {
    _held = _top = id;
    _y = _order.indexOf(id) * _pitch;
  });

  double _start = 0;

  void _move(double dy, double delta) {
    final id = _held;
    if (id == null) return;
    final end = (_order.length - 1) * _pitch;
    setState(() {
      // Stretches a little past the ends instead of stopping dead.
      final raw = _start + dy;
      _y = raw < 0
          ? raw * 0.25
          : raw > end
          ? end + (raw - end) * 0.25
          : raw;
      _lean = (delta * 0.12).clamp(-1.0, 1.0);
      final to = (_y / _pitch).round().clamp(0, _order.length - 1);
      final from = _order.indexOf(id);
      if (to != from) {
        _order
          ..removeAt(from)
          ..insert(to, id);
      }
    });
  }

  void _drop() {
    if (_held == null) return;
    setState(() {
      _held = null;
      _lean = 0;
    });
    var moved = false;
    for (var i = 0; i < _order.length; i++) {
      moved |= _order[i] != widget.order[i];
    }
    if (moved) widget.onReorder([..._order]);
  }

  void _shift(int id, int by) {
    final from = _order.indexOf(id);
    final to = from + by;
    if (to < 0 || to >= _order.length) return;
    setState(() {
      _top = id;
      _order
        ..removeAt(from)
        ..insert(to, id);
    });
    widget.onReorder([..._order]);
  }

  @override
  Widget build(BuildContext context) {
    final ids = [..._order]..sort();
    // The last row touched stays on top until it has landed.
    if (ids.remove(_top)) ids.add(_top);
    return SizedBox(
      height: math.max(0, _order.length * _pitch - widget.gap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [for (final id in ids) _row(id)],
      ),
    );
  }

  Widget _row(int id) {
    final held = _held == id;
    final index = _order.indexOf(id);
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      key: ValueKey(id),
      left: 0,
      right: 0,
      top: 0,
      height: widget.itemHeight,
      child: _Follow(
        value: held ? _y : index * _pitch,
        direct: held,
        spring: widget.spring ?? MotionSprings.snappy,
        child: Semantics(
          label: '${widget.labels[id] ?? id}, ${index + 1} of ${_order.length}',
          excludeSemantics: true,
          customSemanticsActions: {
            if (index > 0)
              const CustomSemanticsAction(label: 'Move up'): () =>
                  _shift(id, -1),
            if (index < _order.length - 1)
              const CustomSemanticsAction(label: 'Move down'): () =>
                  _shift(id, 1),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: (_) {
              _lift(id);
              _start = _y;
              _seen = 0;
            },
            onLongPressMoveUpdate: (d) {
              final dy = d.localOffsetFromOrigin.dy;
              _move(dy, dy - _seen);
              _seen = dy;
            },
            onLongPressEnd: (_) => _drop(),
            onLongPressCancel: _drop,
            child: SpringBuilder(
              value: held ? 1 : 0,
              spring: MotionSprings.bouncy,
              builder: (context, up, _) => SpringBuilder(
                value: _held == id ? _lean : 0,
                spring: MotionSprings.smooth,
                builder: (context, lean, _) => Transform.rotate(
                  angle: lean * widget.tilt,
                  child: Transform.scale(
                    scale: 1 + (widget.lift - 1) * up,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.color ?? scheme.surface,
                        borderRadius: BorderRadius.circular(widget.radius),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.2 * up.clamp(0, 1),
                            ),
                            blurRadius: 24 * up.clamp(0, 1),
                            offset: Offset(0, 10 * up.clamp(0, 1)),
                          ),
                        ],
                      ),
                      child: widget.itemBuilder(context, id),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _seen = 0;
}

/// Sits exactly at [value] while [direct], and springs to it otherwise.
class _Follow extends StatefulWidget {
  const _Follow({
    required this.value,
    required this.direct,
    required this.spring,
    required this.child,
  });
  final double value;
  final bool direct;
  final SpringDescription spring;
  final Widget child;

  @override
  State<_Follow> createState() => _FollowState();
}

class _FollowState extends State<_Follow> with SingleTickerProviderStateMixin {
  late final AnimationController _y = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
  );

  @override
  void didUpdateWidget(_Follow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.direct || Motion.reduced(context)) {
      _y.value = widget.value;
    } else if (oldWidget.value != widget.value || oldWidget.direct) {
      _y.animateWith(
        SpringSimulation(
          widget.spring,
          _y.value,
          widget.value,
          _y.velocity,
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _y,
    child: widget.child,
    builder: (context, child) =>
        Transform.translate(offset: Offset(0, _y.value), child: child),
  );
}
