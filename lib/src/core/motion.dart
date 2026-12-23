import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Shared motion vocabulary.
///
/// This is the only file the components in this library depend on. To lift a
/// single component into your own app, copy its file together with this one.
abstract final class Motion {
  /// Whether the user asked the platform to reduce or remove animation.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Returns [duration], or [Duration.zero] when reduced motion is requested.
  static Duration duration(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  /// Runs [controller] toward [target], or jumps there under reduced motion.
  static void drive(
    BuildContext context,
    AnimationController controller,
    double target, {
    Curve curve = Curves.linear,
  }) {
    // Already there counts as arrived: animating a distance of zero would report
    // a completion that never happened.
    if (reduced(context) || target == controller.value) {
      controller.value = target;
    } else if (target < controller.value) {
      // animateTo always reports forward, then completed. Going down has to
      // end as dismissed, or listeners would mistake a hide for a finish.
      controller.animateBack(target, curve: curve);
    } else {
      controller.animateTo(target, curve: curve);
    }
  }

  /// Plays [controller] from zero, or jumps to the end under reduced motion.
  static void play(BuildContext context, AnimationController controller) {
    if (reduced(context)) {
      // Through the start, as a real run goes, so that every run is reported and
      // not only the first.
      controller
        ..value = controller.lowerBound
        ..value = controller.upperBound;
    } else {
      controller.forward(from: 0);
    }
  }

  /// Calls [callback], waiting for the end of the frame if one is being built.
  ///
  /// Under reduced motion an animation can finish while its parent is still
  /// building, when a callback that calls `setState` would throw.
  static void report(VoidCallback? callback) {
    if (callback == null) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => callback());
    } else {
      callback();
    }
  }

  /// Loops [controller], or parks it at [rest] under reduced motion.
  static void loop(
    BuildContext context,
    AnimationController controller, {
    bool reverse = false,
    double rest = 0,
  }) {
    if (reduced(context)) {
      controller.value = rest;
    } else if (!controller.isAnimating) {
      controller.repeat(reverse: reverse);
    }
  }
}

/// Spring presets, described by perceived duration and bounce.
abstract final class MotionSprings {
  /// No overshoot. Layout changes and anything that carries text.
  static final SpringDescription smooth =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 420),
      );

  /// Quick with a hint of life. The default for direct interaction.
  static final SpringDescription snappy =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 340),
        bounce: 0.18,
      );

  /// Visible overshoot. Confirmations and playful controls.
  static final SpringDescription bouncy =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 480),
        bounce: 0.4,
      );

  /// Loose and wobbly. Use on small elements only.
  static final SpringDescription elastic =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 620),
        bounce: 0.58,
      );
}

/// Curves tuned for interface motion.
abstract final class MotionCurves {
  /// Fast start, long settle. For elements arriving on screen.
  static const Curve enter = Cubic(0.16, 1, 0.3, 1);

  /// Slow start, fast finish. For elements leaving the screen.
  static const Curve exit = Cubic(0.5, 0, 0.9, 0.3);

  /// Symmetrical but weighted to the end. For on-screen travel.
  static const Curve move = Cubic(0.65, 0, 0.2, 1);

  /// A spring sampled as a curve, for use inside intervals and sequences.
  static const Curve spring = SpringCurve(damping: 0.6);
}

/// An underdamped spring normalised to run from 0 to 1 in unit time.
class SpringCurve extends Curve {
  /// Creates a spring curve. Lower [damping] means more overshoot.
  const SpringCurve({this.damping = 0.6})
    : assert(damping > 0 && damping < 1, 'damping must be between 0 and 1');

  /// Damping ratio between 0 (never settles) and 1 (no overshoot).
  final double damping;

  @override
  double transformInternal(double t) {
    final simulation = SpringSimulation(
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: _omega * _omega,
        ratio: damping,
      ),
      0,
      1,
      0,
    );
    return simulation.x(t);
  }

  // Chosen so the oscillation envelope has decayed to 0.1% at t = 1.
  double get _omega => 6.9 / damping;
}

/// Signature for [SpringOffsetBuilder.builder].
typedef OffsetWidgetBuilder =
    Widget Function(BuildContext context, Offset value, Widget? child);

/// Implicitly animates a number with a real spring.
///
/// Behaves like [TweenAnimationBuilder], except that changing [value]
/// mid-flight keeps the current velocity, so interruptions stay smooth.
class SpringBuilder extends StatefulWidget {
  /// Creates a widget that springs toward [value].
  const SpringBuilder({
    super.key,
    required this.value,
    required this.builder,
    this.from,
    this.spring,
    this.child,
    this.onSettled,
  });

  /// The target value.
  final double value;

  /// Where to start on first build. Defaults to [value] (no entrance).
  final double? from;

  /// Spring to use. Defaults to [MotionSprings.snappy].
  final SpringDescription? spring;

  /// Builds the subtree for the current value.
  final ValueWidgetBuilder<double> builder;

  /// Optional subtree that does not depend on the value.
  final Widget? child;

  /// Called whenever the spring comes to rest.
  final VoidCallback? onSettled;

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.from ?? widget.value,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (widget.from != null) _retarget();
    }
  }

  @override
  void didUpdateWidget(SpringBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _retarget();
  }

  void _retarget() {
    if (Motion.reduced(context)) {
      _controller.value = widget.value;
      Motion.report(widget.onSettled);
      return;
    }
    _controller
        .animateWith(
          SpringSimulation(
            widget.spring ?? MotionSprings.snappy,
            _controller.value,
            widget.value,
            _controller.velocity,
            snapToEnd: true,
          ),
        )
        .then((_) {
          if (mounted) widget.onSettled?.call();
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) =>
        widget.builder(context, _controller.value, child),
    child: widget.child,
  );
}

/// Two-dimensional counterpart of [SpringBuilder].
class SpringOffsetBuilder extends StatelessWidget {
  /// Creates a widget that springs toward [value] on both axes.
  const SpringOffsetBuilder({
    super.key,
    required this.value,
    required this.builder,
    this.spring,
    this.child,
  });

  /// The target offset.
  final Offset value;

  /// Spring to use. Defaults to [MotionSprings.snappy].
  final SpringDescription? spring;

  /// Builds the subtree for the current offset.
  final OffsetWidgetBuilder builder;

  /// Optional subtree that does not depend on the offset.
  final Widget? child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    value: value.dx,
    spring: spring,
    child: child,
    builder: (context, dx, child) => SpringBuilder(
      value: value.dy,
      spring: spring,
      child: child,
      builder: (context, dy, child) => builder(context, Offset(dx, dy), child),
    ),
  );
}

/// [AnimatedSize] that accepts [Duration.zero].
///
/// The framework widget asserts when its animation completes during layout,
/// which is exactly what a zero duration asks for.
class MotionSize extends StatelessWidget {
  /// Creates a box that animates to the size of its [child].
  const MotionSize({
    super.key,
    required this.duration,
    required this.child,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.hardEdge,
  });

  /// Time to reach a new size. Zero changes size on the next frame.
  final Duration duration;

  /// Easing.
  final Curve curve;

  /// Edge that stays in place while the size changes.
  final AlignmentGeometry alignment;

  /// How to clip a child larger than the current size.
  final Clip clipBehavior;

  /// The content.
  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: duration == Duration.zero
        ? const Duration(microseconds: 1)
        : duration,
    curve: curve,
    alignment: alignment,
    clipBehavior: clipBehavior,
    child: child,
  );
}

/// Implicitly animates a list of numbers, each keeping its own identity.
///
/// Useful for charts: when data changes, every value travels from what was on
/// screen to its new amount. Added values grow from zero.
class ValuesBuilder extends StatefulWidget {
  /// Creates a builder that animates toward [values].
  const ValuesBuilder({
    super.key,
    required this.values,
    required this.builder,
    this.duration = const Duration(milliseconds: 700),
    this.curve = MotionCurves.move,
    this.stagger = 0,
    this.fromZero = false,
  }) : assert(stagger >= 0 && stagger < 1, 'stagger must be from 0 up to 1');

  /// Target values.
  final List<double> values;

  /// Builds the subtree for the current values.
  final Widget Function(BuildContext context, List<double> values) builder;

  /// Length of the whole change, including the stagger.
  final Duration duration;

  /// Easing of each value.
  final Curve curve;

  /// Share of [duration] spread between the first and the last value.
  final double stagger;

  /// Whether values grow from zero when first shown.
  final bool fromZero;

  @override
  State<ValuesBuilder> createState() => _ValuesBuilderState();
}

class _ValuesBuilderState extends State<ValuesBuilder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late List<double> _from = [
    for (final v in widget.values) widget.fromZero ? 0 : v,
  ];
  bool _started = false;

  late List<double> _to = [...widget.values];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.fromZero) Motion.play(context, _controller);
  }

  @override
  void didUpdateWidget(ValuesBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    final next = widget.values;
    var same = next.length == _to.length;
    for (var i = 0; same && i < next.length; i++) {
      same = next[i] == _to[i];
    }
    if (same) return;
    final n = next.length;
    final shown = _now;
    _from = [for (var i = 0; i < n; i++) i < shown.length ? shown[i] : 0.0];
    _to = [...next];
    Motion.play(context, _controller);
  }

  List<double> get _now {
    final n = _to.length;
    return [
      for (var i = 0; i < n; i++)
        _from[i] + (_to[i] - _from[i]) * _progress(i, n),
    ];
  }

  double _progress(int i, int n) {
    final start = n < 2 ? 0.0 : widget.stagger * i / (n - 1);
    return Interval(
      start,
      start + 1 - widget.stagger,
      curve: widget.curve,
    ).transform(_controller.value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => widget.builder(context, _now),
  );
}
