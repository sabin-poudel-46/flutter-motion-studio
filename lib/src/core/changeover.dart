import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Base for widgets that replace one child with the next.
///
/// Like `AnimatedSwitcher`, a change starts when the new child has another type
/// or key. Both stay mounted meanwhile, and the new one keeps its state when the
/// old one goes. A change of mind half way replaces the child that is arriving.
abstract class ChangeoverState<W extends StatefulWidget> extends State<W>
    with MotionTickers {
  /// For the state of a widget that changes its child.
  ChangeoverState();

  /// Runs from 0 to 1 during a change and rests at 1.
  late final AnimationController change;

  Widget? _leaving;
  Key _leavingKey = UniqueKey(), _currentKey = UniqueKey();

  /// The child of [widget].
  Widget childOf(W widget);

  /// Length of a change.
  Duration get duration;

  /// Called when a change begins.
  void began() {}

  /// Called when the new child is in place.
  void ended() {}

  /// Whether the leaving child is painted over the arriving one.
  bool get leavingOnTop => true;

  /// Wraps the child that goes away.
  Widget wrapLeaving(Widget child);

  /// Wraps the child that comes in. Must build the same widgets at rest.
  Widget wrapArriving(Widget child);

  /// Painted over both.
  Widget? overlay() => null;

  /// Whether a change is under way.
  bool get changing => _leaving != null;

  @override
  void initState() {
    super.initState();
    change = AnimationController(vsync: this, duration: duration, value: 1)
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || _leaving == null) return;
        // Reduced motion completes in the middle of a build.
        Motion.report(() {
          if (!mounted || change.value < 1) return;
          setState(() => _leaving = null);
          ended();
        });
      });
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    change.duration = duration;
    final before = childOf(oldWidget);
    if (Widget.canUpdate(before, childOf(widget))) return;
    if (_leaving == null || change.value > 0.5) {
      _leaving = before;
      _leavingKey = _currentKey;
      began();
      Motion.play(context, change);
    }
    _currentKey = UniqueKey();
  }

  @override
  void dispose() {
    change.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaving = _leaving;
    final layers = [
      KeyedSubtree(key: _currentKey, child: wrapArriving(childOf(widget))),
      if (leaving != null)
        KeyedSubtree(
          key: _leavingKey,
          child: IgnorePointer(
            child: ExcludeSemantics(child: wrapLeaving(leaving)),
          ),
        ),
    ];
    final over = overlay();
    return Stack(
      fit: StackFit.expand,
      children: [
        ...leavingOnTop ? layers : layers.reversed,
        if (over != null) IgnorePointer(child: over),
      ],
    );
  }
}
