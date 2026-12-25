import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Lets anything below it throw a widget into a [CartTarget].
///
/// Wrap the screen once, mark the cart icon with [CartTarget], then call
/// `CartFlight.of(context).fly(...)` from an "add" button.
class CartFlight extends StatefulWidget {
  /// Creates a flight area around [child].
  const CartFlight({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 720),
    this.lift = 90,
    this.landingSize = 22,
    this.spin = -0.5,
  });

  /// The screen that contains both products and cart.
  final Widget child;

  /// Time in the air.
  final Duration duration;

  /// How far above the straight line the flight path rises.
  final double lift;

  /// Size of the flying widget as it drops into the cart.
  final double landingSize;

  /// Rotation at landing, in radians.
  final double spin;

  /// The flight area enclosing [context].
  static CartFlightState of(BuildContext context) {
    final state = context.findAncestorStateOfType<CartFlightState>();
    assert(state != null, 'No CartFlight above this context');
    return state!;
  }

  @override
  State<CartFlight> createState() => CartFlightState();
}

/// Launches flights. Obtain it with [CartFlight.of].
class CartFlightState extends State<CartFlight> with MotionTickers {
  /// Created by [CartFlight]. Reach it through a [GlobalKey].
  CartFlightState();

  final List<_Flight> _flights = [];
  _CartTargetState? _target;

  /// Throws a copy of [child] from the box of [from] into the cart.
  ///
  /// [onLanded] runs as it arrives, which is the moment to raise the count.
  void fly({
    required BuildContext from,
    required Widget child,
    VoidCallback? onLanded,
  }) {
    final target = _target;
    final area = context.findRenderObject()! as RenderBox;
    if (target == null || Motion.reduced(context)) {
      onLanded?.call();
      return;
    }
    Rect rectOf(BuildContext c) {
      final box = c.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: area) & box.size;
    }

    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final flight = _Flight(
      controller,
      rectOf(from),
      rectOf(target.context),
      child,
    );
    setState(() => _flights.add(flight));
    controller.forward().then((_) {
      if (!mounted) return;
      setState(() => _flights.remove(flight));
      controller.dispose();
      if (target.mounted) target._catch();
      onLanded?.call();
    });
  }

  @override
  void dispose() {
    for (final flight in _flights) {
      flight.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      for (final flight in _flights)
        Positioned.fill(
          key: ObjectKey(flight),
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: flight.controller,
                child: RepaintBoundary(child: flight.child),
                builder: (context, child) =>
                    _place(flight, flight.controller.value, child!),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _place(_Flight flight, double t, Widget child) {
    final from = flight.from;
    final to = flight.to.center;
    // Rises with a little hang time, then drops.
    final p = Curves.easeInOutSine.transform(t);
    var top = math.min(from.center.dy, to.dy) - widget.lift;
    // Lower the apex until the whole path stays inside the area.
    double apex(double c) {
      final y0 = from.center.dy;
      final bend = y0 - 2 * c + to.dy;
      if (bend <= 0 || c >= math.min(y0, to.dy)) return math.min(y0, to.dy);
      return (y0 * to.dy - c * c) / bend;
    }

    while (apex(top) < math.min(to.dy, 24) && top < to.dy) {
      top += 4;
    }
    final control = Offset(
      from.center.dx + (to.dx - from.center.dx) * 0.4,
      top,
    );
    final a = Offset.lerp(from.center, control, p)!;
    final b = Offset.lerp(control, to, p)!;
    final center = Offset.lerp(a, b, p)!;
    final shrink = const Interval(
      0,
      0.92,
      curve: Curves.easeInOut,
    ).transform(t);
    final scale = Tween<double>(
      begin: 1,
      end: widget.landingSize / math.max(1, from.longestSide),
    ).transform(shrink);
    final fade = 1 - const Interval(0.9, 1).transform(t);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: from.shift(center - from.center),
          child: Transform.rotate(
            angle: widget.spin * p,
            child: Transform.scale(
              // A small swell on lift-off detaches it from the page.
              scale: scale + 0.1 * math.sin(math.min(1, t * 4) * math.pi),
              child: Opacity(opacity: fade, child: child),
            ),
          ),
        ),
      ],
    );
  }
}

class _Flight {
  _Flight(this.controller, this.from, this.to, this.child);
  final AnimationController controller;
  final Rect from;
  final Rect to;
  final Widget child;
}

/// Marks where flights land, and gives a little when something arrives.
class CartTarget extends StatefulWidget {
  /// Creates a landing spot around [child].
  const CartTarget({super.key, required this.child});

  /// The cart icon.
  final Widget child;

  @override
  State<CartTarget> createState() => _CartTargetState();
}

class _CartTargetState extends State<CartTarget> with MotionTickers {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  CartFlightState? _area;

  void _catch() => Motion.play(context, _bump);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _area = context.findAncestorStateOfType<CartFlightState>()?.._target = this;
  }

  @override
  void dispose() {
    if (_area?._target == this) _area!._target = null;
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _bump,
    child: widget.child,
    builder: (context, child) {
      final t = _bump.value;
      // The weight pushes it down, then it rings out.
      final ring =
          math.exp(-5 * t) * math.sin(t * math.pi * 5) * (t < 1 ? 1 : 0);
      return Transform.translate(
        offset: Offset(0, 7 * ring),
        child: Transform.scale(
          scaleX: 1 + 0.16 * ring,
          scaleY: 1 - 0.16 * ring,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      );
    },
  );
}
