import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

import '../core/motion.dart';

/// Something a [SwipeActionTile] can do.
class SwipeAction {
  /// Creates an action.
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTriggered,
    this.removesTile = false,
  });

  /// Icon revealed behind the tile.
  final IconData icon;

  /// Name announced to assistive technology.
  final String label;

  /// Colour that floods the track once the action is armed.
  final Color color;

  /// Called on release past the threshold.
  final VoidCallback onTriggered;

  /// Whether the tile slides away and closes up afterwards.
  final bool removesTile;
}

/// A list row that shows exactly when a swipe will count.
///
/// Before the threshold the action is grey. At the threshold its colour floods
/// out from the icon, which jumps, so letting go is never a guess.
class SwipeActionTile extends StatefulWidget {
  /// Creates a swipeable row.
  const SwipeActionTile({
    super.key,
    required this.child,
    this.startAction,
    this.endAction,
    this.threshold = 84,
    this.idleColor,
    this.surfaceColor,
    this.radius = 16,
  });

  /// The row.
  final Widget child;

  /// Action for a left-to-right swipe.
  final SwipeAction? startAction;

  /// Action for a right-to-left swipe.
  final SwipeAction? endAction;

  /// Distance at which the action is armed.
  final double threshold;

  /// Track colour before the threshold.
  final Color? idleColor;

  /// Row colour.
  final Color? surfaceColor;

  /// Corner radius.
  final double radius;

  @override
  State<SwipeActionTile> createState() => _SwipeActionTileState();
}

class _SwipeActionTileState extends State<SwipeActionTile>
    with TickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _collapse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  double _width = 1;
  bool _armed = false;
  bool _busy = false;

  SwipeAction? get _action =>
      _x.value > 0 ? widget.startAction : widget.endAction;

  void _update(DragUpdateDetails d) {
    if (_busy) return;
    var next = _x.value + d.primaryDelta!;
    if (next > 0 && widget.startAction == null) next = 0;
    if (next < 0 && widget.endAction == null) next = 0;
    _x.value = next;
    final armed = next.abs() >= widget.threshold;
    if (armed != _armed) setState(() => _armed = armed);
  }

  Future<void> _end(DragEndDetails d) async {
    if (_busy) return;
    final action = _action;
    if (_armed && action != null) {
      await _trigger(action, _x.value.sign, d.primaryVelocity ?? 0);
    } else {
      _return(d.primaryVelocity ?? 0);
    }
  }

  void _return(double velocity) {
    if (Motion.reduced(context)) {
      _x.value = 0;
    } else {
      _x.animateWith(
        SpringSimulation(
          MotionSprings.snappy,
          _x.value,
          0,
          velocity,
          snapToEnd: true,
        ),
      );
    }
    setState(() => _armed = false);
  }

  Future<void> _trigger(
    SwipeAction action,
    double side,
    double velocity,
  ) async {
    if (!action.removesTile) {
      action.onTriggered();
      _return(velocity);
      return;
    }
    _busy = true;
    if (!Motion.reduced(context)) {
      try {
        await _x
            .animateTo(
              _width * side,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            )
            .orCancel;
        await _collapse.animateTo(0, curve: MotionCurves.move).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted) action.onTriggered();
  }

  @override
  void dispose() {
    _x.dispose();
    _collapse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      customSemanticsActions: {
        for (final action in [widget.startAction, widget.endAction])
          if (action != null)
            CustomSemanticsAction(label: action.label): action.onTriggered,
      },
      child: SizeTransition(
        sizeFactor: _collapse,
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => _x.stop(),
              onHorizontalDragUpdate: _update,
              onHorizontalDragEnd: _end,
              onHorizontalDragCancel: () {
                if (!_busy && _x.value != 0) _return(0);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.radius),
                child: AnimatedBuilder(
                  animation: _x,
                  child: Material(
                    color: widget.surfaceColor ?? scheme.surface,
                    borderRadius: BorderRadius.circular(widget.radius),
                    child: widget.child,
                  ),
                  builder: (context, row) => Stack(
                    children: [
                      if (_action != null && _x.value != 0)
                        Positioned.fill(child: _buildTrack(scheme, _action!)),
                      Transform.translate(
                        offset: Offset(_x.value, 0),
                        // The row owns the full width, however short its
                        // content, so it can be grabbed anywhere.
                        child: SizedBox(width: box.maxWidth, child: row),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTrack(ColorScheme scheme, SwipeAction action) {
    final right = _x.value > 0;
    final pull = (_x.value.abs() / widget.threshold).clamp(0.0, 1.0);
    // Past the threshold the icon travels with the tile's edge.
    final follow = math.max(0.0, _x.value.abs() - widget.threshold);
    final inset = 28 + follow * 0.5;
    return SpringBuilder(
      value: _armed ? 1 : 0,
      spring: MotionSprings.bouncy,
      builder: (context, armed, _) => CustomPaint(
        painter: _FloodPainter(
          t: armed,
          origin: right ? inset : -inset,
          idle: widget.idleColor ?? scheme.surfaceContainerHighest,
          color: action.color,
        ),
        child: Align(
          alignment: right ? Alignment.centerLeft : Alignment.centerRight,
          child: Transform.translate(
            offset: Offset(right ? inset - 13 : -(inset - 13), 0),
            child: Transform.scale(
              scale: 0.5 + 0.4 * pull + 0.25 * armed,
              child: Icon(
                action.icon,
                size: 26,
                color: Color.lerp(
                  scheme.onSurfaceVariant,
                  Colors.white,
                  armed.clamp(0, 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloodPainter extends CustomPainter {
  _FloodPainter({
    required this.t,
    required this.origin,
    required this.idle,
    required this.color,
  });

  final double t;
  final double origin;
  final Color idle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = idle);
    if (t <= 0) return;
    final x = origin > 0 ? origin : size.width + origin;
    canvas.drawCircle(
      Offset(x, size.height / 2),
      size.width * 1.1 * math.pow(t.clamp(0, 1), 1.4),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FloodPainter old) =>
      old.t != t || old.origin != origin || old.color != color;
}
