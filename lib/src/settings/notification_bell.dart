import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A bell that rings when its count goes up.
///
/// Body and clapper swing out of phase, which is what makes it read as a bell
/// rather than a shaking icon.
class NotificationBell extends StatefulWidget {
  /// Creates a notification bell.
  const NotificationBell({
    super.key,
    required this.count,
    this.onPressed,
    this.size = 40,
    this.color,
    this.badgeColor,
    this.maxCount = 99,
    this.duration = const Duration(milliseconds: 1300),
    this.swing = 0.42,
  });

  /// Unread notifications. Zero hides the badge.
  final int count;

  /// Called when tapped.
  final VoidCallback? onPressed;

  /// Icon size.
  final double size;

  /// Bell colour.
  final Color? color;

  /// Badge colour. Defaults to the theme's error colour.
  final Color? badgeColor;

  /// Counts above this are shown with a plus sign.
  final int maxCount;

  /// Time for the swing to die down.
  final Duration duration;

  /// Initial swing in radians.
  final double swing;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );

  @override
  void didUpdateWidget(NotificationBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ring.duration = widget.duration;
    if (widget.count > oldWidget.count) Motion.play(context, _ring);
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badge = widget.badgeColor ?? scheme.error;
    final size = widget.size;
    final text = widget.count > widget.maxCount
        ? '${widget.maxCount}+'
        : '${widget.count}';
    return Semantics(
      button: widget.onPressed != null,
      liveRegion: true,
      label: 'Notifications',
      value: '${widget.count} unread',
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: SizedBox.square(
          dimension: math.max(48, size * 1.3),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _BellPainter(
                    _ring,
                    widget.color ?? scheme.onSurface,
                    widget.swing,
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(1, -0.95),
                child: SpringBuilder(
                  value: widget.count > 0 ? 1 : 0,
                  spring: MotionSprings.bouncy,
                  builder: (context, t, child) =>
                      Transform.scale(scale: math.max(0, t), child: child),
                  child: Container(
                    constraints: BoxConstraints(
                      minWidth: size * 0.52,
                      minHeight: size * 0.52,
                    ),
                    padding: EdgeInsets.symmetric(horizontal: size * 0.13),
                    alignment: Alignment.center,
                    transformAlignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badge,
                      borderRadius: BorderRadius.circular(size),
                    ),
                    child: AnimatedSwitcher(
                      duration: Motion.duration(
                        context,
                        const Duration(milliseconds: 260),
                      ),
                      transitionBuilder: (child, animation) => SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.7),
                          end: Offset.zero,
                        ).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: Text(
                        text,
                        key: ValueKey(text),
                        style: TextStyle(
                          fontSize: size * 0.3,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ).shrinkWrapped,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on Widget {
  /// Lets the badge size itself to its text inside the [Align].
  Widget get shrinkWrapped =>
      IntrinsicWidth(child: IntrinsicHeight(child: this));
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.ring, this.color, this.swing) : super(repaint: ring);

  final Animation<double> ring;
  final Color color;
  final double swing;

  double _pendulum(double t, double lag) {
    final p = (t - lag).clamp(0.0, 1.0);
    return math.sin(p * math.pi * 9) * math.exp(-3.4 * p) * (1 - p) * swing;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = ring.value;
    final u = size.shortestSide;
    final paint = Paint()..color = color;
    final pivot = Offset(size.width / 2, u * 0.1);

    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(_pendulum(t, 0.05) * 1.25)
      ..drawCircle(Offset(0, u * 0.76), u * 0.105, paint)
      ..restore()
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(_pendulum(t, 0));
    final bell = Path()
      ..moveTo(-u * 0.07, 0)
      ..cubicTo(-u * 0.07, -u * 0.1, u * 0.07, -u * 0.1, u * 0.07, 0)
      ..cubicTo(u * 0.25, u * 0.05, u * 0.29, u * 0.2, u * 0.29, u * 0.36)
      ..cubicTo(u * 0.29, u * 0.52, u * 0.33, u * 0.56, u * 0.39, u * 0.62)
      ..quadraticBezierTo(u * 0.41, u * 0.69, u * 0.33, u * 0.69)
      ..lineTo(-u * 0.33, u * 0.69)
      ..quadraticBezierTo(-u * 0.41, u * 0.69, -u * 0.39, u * 0.62)
      ..cubicTo(-u * 0.33, u * 0.56, -u * 0.29, u * 0.52, -u * 0.29, u * 0.36)
      ..cubicTo(-u * 0.29, u * 0.2, -u * 0.25, u * 0.05, -u * 0.07, 0)
      ..close();
    canvas
      ..drawPath(bell, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_BellPainter old) =>
      old.color != color || old.swing != swing;
}
