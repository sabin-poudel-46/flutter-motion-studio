import 'package:flutter/widgets.dart';

import '../core/motion.dart';

/// Brings a column of widgets on screen one after another.
///
/// One controller drives every child through overlapping intervals, so a form
/// with twelve rows costs the same ticker as a form with two.
class StaggeredEntrance extends StatefulWidget {
  /// Creates a staggered column.
  const StaggeredEntrance({
    super.key,
    required this.children,
    this.visible = true,
    this.itemDuration = const Duration(milliseconds: 700),
    this.stagger = const Duration(milliseconds: 70),
    this.offset = const Offset(0, 32),
    this.beginScale = 0.96,
    this.curve = MotionCurves.enter,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.onCompleted,
  });

  /// Rows to reveal, top to bottom.
  final List<Widget> children;

  /// Set to false to play the sequence backwards and hide the content.
  final bool visible;

  /// How long each row takes to arrive.
  final Duration itemDuration;

  /// Delay between consecutive rows.
  final Duration stagger;

  /// Where each row travels from, in logical pixels.
  final Offset offset;

  /// Scale of each row before it arrives.
  final double beginScale;

  /// Easing applied to every row.
  final Curve curve;

  /// Horizontal alignment of the rows.
  final CrossAxisAlignment crossAxisAlignment;

  /// Called when the last row has settled.
  final VoidCallback? onCompleted;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _total)
        ..addStatusListener((status) {
          if (status.isCompleted) Motion.report(widget.onCompleted);
        });
  bool _started = false;

  Duration get _total =>
      widget.itemDuration +
      widget.stagger *
          (widget.children.length - 1).clamp(0, widget.children.length);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.visible) _controller.forward();
  }

  @override
  void didUpdateWidget(StaggeredEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = _total;
    if (oldWidget.visible != widget.visible) {
      widget.visible ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _slot(int index) {
    final total = _total.inMicroseconds;
    final start = widget.stagger.inMicroseconds * index / total;
    final end = start + widget.itemDuration.inMicroseconds / total;
    return _controller.drive(
      CurveTween(curve: Interval(start, end.clamp(0, 1), curve: widget.curve)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: widget.crossAxisAlignment,
      children: [
        for (final (index, child) in widget.children.indexed)
          _Row(
            animation: _slot(index),
            offset: reduced ? Offset.zero : widget.offset,
            beginScale: reduced ? 1 : widget.beginScale,
            child: child,
          ),
      ],
    );
  }
}

class _Row extends AnimatedWidget {
  const _Row({
    required Animation<double> animation,
    required this.offset,
    required this.beginScale,
    required this.child,
  }) : super(listenable: animation);

  final Offset offset;
  final double beginScale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final t = animation.value;
    return FadeTransition(
      opacity: animation,
      child: Transform.translate(
        offset: offset * (1 - t),
        child: Transform.scale(
          scale: beginScale + (1 - beginScale) * t,
          child: child,
        ),
      ),
    );
  }
}
