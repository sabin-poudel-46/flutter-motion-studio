import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Plays an entrance the first time its child scrolls into view.
///
/// Works inside any scrollable. Rows that appear in the same frame are spaced
/// out by [index], so a screenful arrives as a wave instead of a block.
class RevealOnScroll extends StatefulWidget {
  /// Creates a scroll-triggered entrance.
  const RevealOnScroll({
    super.key,
    required this.child,
    this.index = 0,
    this.stagger = const Duration(milliseconds: 60),
    this.duration = const Duration(milliseconds: 720),
    this.offset = const Offset(0, 56),
    this.beginScale = 0.92,
    this.beginTilt = 0.35,
    this.threshold = 0.12,
    this.curve = MotionCurves.enter,
  });

  /// Content to reveal.
  final Widget child;

  /// Position in the list, used to stagger rows that arrive together.
  final int index;

  /// Delay per step of [index], cycling every six rows.
  final Duration stagger;

  /// Length of the entrance.
  final Duration duration;

  /// Where the child travels from.
  final Offset offset;

  /// Starting scale.
  final double beginScale;

  /// Starting tilt away from the viewer, in radians.
  final double beginTilt;

  /// Fraction of the child that must be visible to start.
  final double threshold;

  /// Easing.
  final Curve curve;

  @override
  State<RevealOnScroll> createState() => _RevealOnScrollState();
}

class _RevealOnScrollState extends State<RevealOnScroll>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  ScrollPosition? _position;
  bool _revealed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_check);
    _position = Scrollable.maybeOf(context)?.position;
    if (_revealed) return;
    if (Motion.reduced(context) || _position == null) {
      _revealed = true;
      _controller.value = 1;
      return;
    }
    _position!.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check(initial: true));
  }

  void _check({bool initial = false}) {
    if (_revealed || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final viewport =
        Scrollable.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || viewport == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final visible = viewport.size.height - top;
    if (visible < box.size.height * widget.threshold) return;
    _revealed = true;
    _position?.removeListener(_check);
    // While scrolling, rows already arrive one at a time.
    final delay = initial ? widget.stagger * (widget.index % 6) : Duration.zero;
    final total = widget.duration + delay;
    _controller
      ..duration = total
      ..value = 0;
    setState(() {
      _lag = delay.inMicroseconds / math.max(1, total.inMicroseconds);
    });
    _controller.forward();
  }

  double _lag = 0;

  @override
  void dispose() {
    _position?.removeListener(_check);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Interval(
        _lag,
        1,
        curve: widget.curve,
      ).transform(_controller.value);
      return Opacity(
        opacity: t.clamp(0, 1),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..translateByDouble(
              widget.offset.dx * (1 - t),
              widget.offset.dy * (1 - t),
              0,
              1,
            )
            ..rotateX(-widget.beginTilt * (1 - t))
            ..scaleByDouble(
              widget.beginScale + (1 - widget.beginScale) * t,
              widget.beginScale + (1 - widget.beginScale) * t,
              1,
              1,
            ),
          child: child,
        ),
      );
    },
  );
}
