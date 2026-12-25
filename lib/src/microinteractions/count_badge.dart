import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Badge that rolls its number and gives a small kick on every change.
class CountBadge extends StatefulWidget {
  /// Creates a badge over [child].
  const CountBadge({
    super.key,
    required this.count,
    required this.child,
    this.maxCount = 99,
    this.showZero = false,
    this.color,
    this.textColor = Colors.white,
    this.alignment = Alignment.topRight,
    this.offset = const Offset(8, -8),
    this.height = 24,
  });

  /// Number to show.
  final int count;

  /// The widget being badged.
  final Widget child;

  /// Counts above this are shown with a plus sign.
  final int maxCount;

  /// Whether to keep the badge at zero.
  final bool showZero;

  /// Badge colour. Defaults to the theme's error colour.
  final Color? color;

  /// Number colour.
  final Color textColor;

  /// Corner of [child] to sit on.
  final Alignment alignment;

  /// Nudge from that corner.
  final Offset offset;

  /// Badge height.
  final double height;

  @override
  State<CountBadge> createState() => _CountBadgeState();
}

class _CountBadgeState extends State<CountBadge> {
  bool _up = true;
  int _changes = 0;

  @override
  void didUpdateWidget(CountBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) {
      _up = widget.count > oldWidget.count;
      _changes++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.count > 0 || widget.showZero;
    final text = widget.count > widget.maxCount
        ? '${widget.maxCount}+'
        : '${widget.count}';
    final time = Motion.duration(context, const Duration(milliseconds: 340));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: Align(
            alignment: widget.alignment,
            child: Transform.translate(
              offset: widget.offset,
              child: Semantics(
                label: visible ? '${widget.count} new' : null,
                excludeSemantics: true,
                child: SpringBuilder(
                  value: visible ? 1 : 0,
                  spring: MotionSprings.bouncy,
                  builder: (context, shown, child) =>
                      Transform.scale(scale: math.max(0, shown), child: child),
                  // Each change replays a kick from squashed to rest.
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_changes),
                    tween: Tween(begin: _changes == 0 ? 1 : 0, end: 1),
                    duration: time * 1.5,
                    curve: const SpringCurve(damping: 0.36),
                    builder: (context, t, child) => Transform.scale(
                      scaleX: 0.74 + 0.26 * t,
                      scaleY: 1.3 - 0.3 * t,
                      child: child,
                    ),
                    child: _pill(context, text, time),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(BuildContext context, String text, Duration time) => Container(
    height: widget.height,
    constraints: BoxConstraints(minWidth: widget.height),
    padding: EdgeInsets.symmetric(horizontal: widget.height * 0.26),
    decoration: BoxDecoration(
      color: widget.color ?? Theme.of(context).colorScheme.error,
      borderRadius: BorderRadius.circular(widget.height),
    ),
    child: ClipRect(
      child: MotionSize(
        duration: time,
        curve: MotionCurves.enter,
        child: Center(
          widthFactor: 1,
          child: _RollingText(
            text: text,
            up: _up,
            duration: time,
            style: TextStyle(
              fontSize: widget.height * 0.56,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: widget.textColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RollingText extends StatelessWidget {
  const _RollingText({
    required this.text,
    required this.up,
    required this.duration,
    required this.style,
  });

  final String text;
  final bool up;
  final Duration duration;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: duration,
    switchInCurve: MotionCurves.enter,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, animation) {
      final incoming = child.key == ValueKey(text);
      final direction = (up ? 1.0 : -1.0) * (incoming ? 1 : -1);
      return SlideTransition(
        position: Tween(
          begin: Offset(0, 1.1 * direction),
          end: Offset.zero,
        ).animate(animation),
        child: FadeTransition(opacity: animation, child: child),
      );
    },
    child: Text(text, key: ValueKey(text), maxLines: 1, style: style),
  );
}
