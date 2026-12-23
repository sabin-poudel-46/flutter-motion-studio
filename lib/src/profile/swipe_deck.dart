import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

import '../core/motion.dart';

/// A stack of cards dismissed by throwing them.
///
/// The card leaves with the speed of the finger, and the cards beneath rise in
/// proportion to how far it has travelled.
class SwipeDeck extends StatefulWidget {
  /// Creates a deck.
  const SwipeDeck({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.onSwiped,
    this.loop = true,
    this.visibleCards = 3,
    this.stackOffset = 18,
    this.stackScale = 0.06,
    this.threshold = 0.32,
    this.maxRotation = 0.22,
    this.acceptStamp,
    this.rejectStamp,
    this.emptyBuilder,
  });

  /// Number of cards.
  final int itemCount;

  /// Builds a card.
  final IndexedWidgetBuilder itemBuilder;

  /// Called with the card index and whether it left to the right.
  final void Function(int index, bool accepted)? onSwiped;

  /// Whether to start over after the last card.
  final bool loop;

  /// Cards drawn at once.
  final int visibleCards;

  /// Vertical distance between stacked cards.
  final double stackOffset;

  /// Scale lost per level of depth.
  final double stackScale;

  /// Fraction of the width that counts as a decision.
  final double threshold;

  /// Tilt in radians at full travel.
  final double maxRotation;

  /// Overlay that fades in while dragging right.
  final Widget? acceptStamp;

  /// Overlay that fades in while dragging left.
  final Widget? rejectStamp;

  /// Shown once every card has gone, when [loop] is false.
  final WidgetBuilder? emptyBuilder;

  @override
  State<SwipeDeck> createState() => _SwipeDeckState();
}

class _SwipeDeckState extends State<SwipeDeck> with TickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _y = AnimationController.unbounded(
    vsync: this,
  );
  int _top = 0;
  double _width = 1;
  double _grip = 1;
  bool _leaving = false;

  void _start(DragStartDetails details, double height) {
    // Grabbing below the middle makes the card pivot the other way.
    _grip = details.localPosition.dy > height * 0.6 ? -1 : 1;
    _x.stop();
    _y.stop();
  }

  void _update(DragUpdateDetails details) {
    if (_leaving) return;
    _x.value += details.delta.dx;
    _y.value += details.delta.dy;
  }

  void _end(DragEndDetails details) {
    if (_leaving) return;
    final v = details.velocity.pixelsPerSecond;
    final flung = v.dx.abs() > 800 && v.dx.sign == _x.value.sign;
    if (flung || _x.value.abs() > _width * widget.threshold) {
      _dismiss(_x.value >= 0, v);
    } else {
      _spring(_x, 0, v.dx, MotionSprings.bouncy);
      _spring(_y, 0, v.dy, MotionSprings.bouncy);
    }
  }

  Future<void> _dismiss(bool right, Offset velocity) async {
    _leaving = true;
    final target = _width * 1.7 * (right ? 1 : -1);
    if (!Motion.reduced(context)) {
      unawaited(
        _spring(
          _y,
          _y.value + velocity.dy * 0.15,
          velocity.dy,
          MotionSprings.smooth,
        ),
      );
      try {
        await _spring(_x, target, velocity.dx, MotionSprings.smooth).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    final gone = _top;
    _x.value = 0;
    _y
      ..stop()
      ..value = 0;
    setState(() {
      _leaving = false;
      _top++;
    });
    widget.onSwiped?.call(gone % widget.itemCount, right);
  }

  TickerFuture _spring(
    AnimationController c,
    double target,
    double velocity,
    SpringDescription spring,
  ) => c.animateWith(
    SpringSimulation(
      spring,
      c.value,
      target,
      velocity,
      // Off-screen precision is invisible; do not make the next card wait.
      tolerance: const Tolerance(distance: 2, velocity: 20),
      snapToEnd: true,
    ),
  );

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  bool _exists(int index) => widget.loop || index < widget.itemCount;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _width = box.maxWidth;
      if (!_exists(_top)) {
        return widget.emptyBuilder?.call(context) ?? const SizedBox();
      }
      return Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Accept'): () =>
              _dismiss(true, Offset.zero),
          const CustomSemanticsAction(label: 'Reject'): () =>
              _dismiss(false, Offset.zero),
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_x, _y]),
          builder: (context, _) {
            final progress = (_x.value.abs() / (_width * 0.75)).clamp(0.0, 1.0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (var level = widget.visibleCards; level >= 0; level--)
                  if (_exists(_top + level) &&
                      // Never show one item twice in the same pile.
                      (level == 0 || level < widget.itemCount))
                    _positioned(level, progress, box.maxHeight),
              ],
            );
          },
        ),
      );
    },
  );

  Widget _positioned(int level, double progress, double height) {
    final index = _top + level;
    final card = KeyedSubtree(
      key: ValueKey(index),
      child: RepaintBoundary(
        child: widget.itemBuilder(context, index % widget.itemCount),
      ),
    );
    if (level > 0) {
      final depth = level - progress;
      return Positioned.fill(
        key: ValueKey(index),
        child: ExcludeSemantics(
          child: Opacity(
            // The deepest card fades in so new cards never pop.
            opacity: (widget.visibleCards - depth).clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, widget.stackOffset * depth),
              child: Transform.scale(
                scale: 1 - widget.stackScale * depth,
                alignment: Alignment.bottomCenter,
                child: card,
              ),
            ),
          ),
        ),
      );
    }
    final x = _x.value;
    final decided = (x.abs() / (_width * widget.threshold)).clamp(0.0, 1.0);
    final stamp = x > 0 ? widget.acceptStamp : widget.rejectStamp;
    return Positioned.fill(
      key: ValueKey(index),
      child: Transform.translate(
        offset: Offset(x, _y.value),
        child: Transform.rotate(
          angle: (x / _width).clamp(-1.5, 1.5) * widget.maxRotation * _grip,
          child: GestureDetector(
            onPanStart: (d) => _start(d, height),
            onPanUpdate: _update,
            onPanEnd: _end,
            child: Stack(
              fit: StackFit.expand,
              children: [
                card,
                if (stamp != null && decided > 0)
                  Align(
                    alignment: x > 0
                        ? const Alignment(-0.8, -0.85)
                        : const Alignment(0.8, -0.85),
                    child: Opacity(
                      opacity: decided,
                      child: Transform.scale(
                        scale: 1.4 - 0.4 * math.pow(decided, 0.5),
                        child: stamp,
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
