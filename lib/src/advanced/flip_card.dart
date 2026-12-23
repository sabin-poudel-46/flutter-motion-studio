import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// Two-sided card turned by tapping or by dragging it round.
///
/// A drag maps directly to rotation and a flick carries its speed into the
/// spring, so the card can be spun more than one face at a time.
class FlipCard extends StatefulWidget {
  /// Creates a flip card.
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    this.axis = Axis.horizontal,
    this.perspective = 0.0012,
    this.lift = 0.08,
    this.spring,
    this.onFlipped,
    this.semanticLabel = 'Flip card',
  });

  /// Side shown first.
  final Widget front;

  /// Other side.
  final Widget back;

  /// Direction of the flip.
  final Axis axis;

  /// Strength of the perspective.
  final double perspective;

  /// Extra scale at the midpoint of the turn.
  final double lift;

  /// Settling spring.
  final SpringDescription? spring;

  /// Called with true when the front ends up showing.
  final ValueChanged<bool>? onFlipped;

  /// Accessibility label for the flip action.
  final String semanticLabel;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  /// Rotation in half-turns. Even values show the front.
  late final AnimationController _turn = AnimationController.unbounded(
    vsync: this,
  );
  int _rest = 0;
  double _extent = 300;

  static final _spring = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 620),
    bounce: 0.28,
  );

  void _settle(int target, double velocity) {
    final changed = target.isEven != _rest.isEven;
    _rest = target;
    if (Motion.reduced(context)) {
      _turn.value = target.toDouble();
    } else {
      _turn.animateWith(
        SpringSimulation(
          widget.spring ?? _spring,
          _turn.value,
          target.toDouble(),
          velocity,
          snapToEnd: true,
        ),
      );
    }
    if (changed) widget.onFlipped?.call(target.isEven);
  }

  void _drag(DragUpdateDetails d) => _turn.value += d.primaryDelta! / _extent;

  void _dragEnd(DragEndDetails d) {
    final v = d.primaryVelocity! / _extent;
    // Project where the flick would coast to, then land on the nearest face.
    _settle((_turn.value + (v * 0.16).clamp(-1.4, 1.4)).round(), v);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.axis == Axis.horizontal;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Builder(
        builder: (context) {
          void grab(DragStartDetails _) {
            // Half a turn is one card width of travel, whatever space the
            // parent offers.
            final size = context.size ?? Size.zero;
            _extent = math.max(120, horizontal ? size.width : size.height);
            _turn.stop();
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _settle(_rest + 1, 0),
            onHorizontalDragStart: horizontal ? grab : null,
            onHorizontalDragUpdate: horizontal ? _drag : null,
            onHorizontalDragEnd: horizontal ? _dragEnd : null,
            onVerticalDragStart: horizontal ? null : grab,
            onVerticalDragUpdate: horizontal ? null : _drag,
            onVerticalDragEnd: horizontal ? null : _dragEnd,
            child: AnimatedBuilder(
              animation: _turn,
              builder: (context, _) {
                final angle = _turn.value * math.pi;
                final front = math.cos(angle) >= 0;
                final edge = math.sin(angle).abs();
                final transform = Matrix4.identity()
                  ..setEntry(3, 2, widget.perspective);
                horizontal
                    ? transform.rotateY(angle)
                    : transform.rotateX(-angle);
                final scale = 1 + widget.lift * edge;
                transform.scaleByDouble(scale, scale, 1, 1);
                return Transform(
                  alignment: Alignment.center,
                  transform: transform,
                  child: Stack(
                    children: [
                      _Face(visible: front, child: widget.front),
                      Positioned.fill(
                        child: _Face(
                          visible: !front,
                          child: Transform.flip(
                            flipX: horizontal,
                            flipY: !horizontal,
                            child: widget.back,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Keeps a face's state and size while it is turned away, but not its taps or
/// its place in the accessibility tree.
class _Face extends StatelessWidget {
  const _Face({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: child,
  );
}
