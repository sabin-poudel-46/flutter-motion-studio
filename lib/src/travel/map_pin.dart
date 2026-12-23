import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Marker that drops onto a map and opens into a label when selected.
///
/// Its bottom centre is the location. Place it with a [FractionalTranslation]
/// of (-0.5, -1).
class MapPin extends StatefulWidget {
  /// Creates a pin.
  const MapPin({
    super.key,
    required this.label,
    required this.icon,
    this.selected = false,
    this.onTap,
    this.color,
    this.foregroundColor,
    this.size = 44,
    this.dropHeight = 120,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 820),
  });

  /// Shown when selected; always read by screen readers.
  final String label;

  /// Icon in the head.
  final IconData icon;

  /// Whether the label is open.
  final bool selected;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Pin colour. Defaults to primary.
  final Color? color;

  /// Icon and label colour. Defaults to the theme's on-primary.
  final Color? foregroundColor;

  /// Head diameter. At least 44 keeps it easy to hit.
  final double size;

  /// How far above the map it starts.
  final double dropHeight;

  /// Wait before dropping, for staggering several pins.
  final Duration delay;

  /// Length of the drop and bounce.
  final Duration duration;

  @override
  State<MapPin> createState() => _MapPinState();
}

class _MapPinState extends State<MapPin> with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.play(context, _drop);
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    final ink = widget.foregroundColor ?? scheme.onPrimary;
    final tail = widget.size * 0.28;
    final head = Semantics(
      button: widget.onTap != null,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SpringBuilder(
          value: widget.selected ? 1 : 0,
          spring: MotionSprings.snappy,
          builder: (context, open, _) => CustomPaint(
            painter: _BalloonPainter(color, tail),
            child: Padding(
              padding: EdgeInsets.only(bottom: tail),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: widget.size,
                    child: Icon(
                      widget.icon,
                      size: widget.size * 0.5,
                      color: ink,
                    ),
                  ),
                  ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: math.max(0, open),
                      child: Padding(
                        padding: EdgeInsets.only(right: widget.size * 0.42),
                        child: Opacity(
                          opacity: const Interval(
                            0.3,
                            1,
                          ).transform(open.clamp(0, 1)),
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: ink,
                              fontSize: widget.size * 0.34,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final wait =
        widget.delay.inMicroseconds /
        (widget.delay + widget.duration).inMicroseconds;
    return AnimatedBuilder(
      animation: _drop,
      child: head,
      builder: (context, child) {
        final t = ((_drop.value - wait) / (1 - wait)).clamp(0.0, 1.0);
        const land = 0.42;
        final fall = (t / land).clamp(0.0, 1.0);
        final after = ((t - land) / (1 - land)).clamp(0.0, 1.0);
        // Gravity down, one small rebound, squash on each contact.
        final height =
            widget.dropHeight * (1 - fall * fall) +
            math.sin(math.min(1, after * 1.8) * math.pi) *
                widget.dropHeight *
                0.1 *
                (after > 0 ? 1 : 0);
        final squash = after > 0
            ? 0.28 * math.exp(-6 * after) * math.cos(after * math.pi * 5)
            : -0.1 * fall;
        return CustomPaint(
          painter: _GroundPainter(
            near: 1 - height / math.max(1, widget.dropHeight),
            ripple: after,
            color: color,
            visible: t > 0,
          ),
          child: Opacity(
            opacity: math.min(1, fall * 4),
            child: Transform.translate(
              offset: Offset(0, -height),
              child: Transform.scale(
                scaleX: 1 + squash * 0.7,
                scaleY: 1 - squash,
                alignment: Alignment.bottomCenter,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shadow and contact ripple, foreshortened to lie on the map.
class _GroundPainter extends CustomPainter {
  _GroundPainter({
    required this.near,
    required this.ripple,
    required this.color,
    required this.visible,
  });
  final double near;
  final double ripple;
  final Color color;
  final bool visible;

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible) return;
    final foot = Offset(size.width / 2, size.height);
    if (ripple > 0 && ripple < 1) {
      final r = 46 * Curves.easeOutCubic.transform(ripple);
      canvas.drawOval(
        Rect.fromCenter(center: foot, width: r * 2, height: r * 0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - ripple)
          ..color = color.withValues(alpha: 0.7 * (1 - ripple)),
      );
    }
    final n = near.clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: foot, width: 30 - 14 * n, height: 11 - 5 * n),
      Paint()..color = Colors.black.withValues(alpha: 0.08 + 0.22 * n),
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) => true;
}

class _BalloonPainter extends CustomPainter {
  _BalloonPainter(this.color, this.tail);
  final Color color;
  final double tail;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - tail;
    final r = h / 2;
    final c = size.width / 2;
    // A pill whose underside runs into a point without a crease.
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r))
      ..arcToPoint(Offset(size.width - r, h), radius: Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, r), radius: Radius.circular(r))
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    final point = Path()
      ..moveTo(c - r * 0.72, h - r * 0.31)
      ..quadraticBezierTo(c - r * 0.2, h + tail * 0.1, c - 2, size.height - 2)
      ..quadraticBezierTo(c, size.height, c + 2, size.height - 2)
      ..quadraticBezierTo(
        c + r * 0.2,
        h + tail * 0.1,
        c + r * 0.72,
        h - r * 0.31,
      )
      ..close();
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(point, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.color != color || old.tail != tail;
}
