import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Bottom bar with a surface that dips to hold the selected icon.
///
/// On change the bubble sinks through the bar, the dip slides across with it,
/// and it surfaces under the new icon.
class LiquidNavBar extends StatefulWidget {
  /// Creates a liquid navigation bar.
  const LiquidNavBar({
    super.key,
    required this.icons,
    required this.labels,
    required this.currentIndex,
    required this.onChanged,
    this.height = 68,
    this.bubbleSize = 54,
    this.backgroundColor,
    this.bubbleColor,
    this.iconColor,
    this.selectedIconColor,
    this.duration = const Duration(milliseconds: 720),
  });

  /// Destination icons.
  final List<IconData> icons;

  /// Accessibility labels, one per icon.
  final List<String> labels;

  /// Selected index.
  final int currentIndex;

  /// Called with the tapped index.
  final ValueChanged<int> onChanged;

  /// Height of the bar itself. The bubble rises above it.
  final double height;

  /// Bubble diameter.
  final double bubbleSize;

  /// Bar colour. Defaults to surface.
  final Color? backgroundColor;

  /// Bubble colour. Defaults to primary.
  final Color? bubbleColor;

  /// Icon colour in the bar.
  final Color? iconColor;

  /// Icon colour in the bubble.
  final Color? selectedIconColor;

  /// Length of the move.
  final Duration duration;

  @override
  State<LiquidNavBar> createState() => _LiquidNavBarState();
}

class _LiquidNavBarState extends State<LiquidNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late double _from = widget.currentIndex.toDouble();
  late int _fromIcon = widget.currentIndex;

  double get _position {
    final t = const Interval(
      0.08,
      0.84,
      curve: MotionCurves.move,
    ).transform(_controller.value);
    return _from + (widget.currentIndex - _from) * t;
  }

  /// 0 when floating, 1 when fully submerged.
  double get _dive {
    final t = _controller.value;
    if (t < 0.4) return Curves.easeInCubic.transform(t / 0.4);
    if (t < 0.5) return 1;
    return 1 - const SpringCurve(damping: 0.62).transform((t - 0.5) / 0.5);
  }

  @override
  void didUpdateWidget(LiquidNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.currentIndex != widget.currentIndex) {
      // Start from wherever the dip is right now, even mid-flight.
      final t = const Interval(
        0.08,
        0.84,
        curve: MotionCurves.move,
      ).transform(_controller.value);
      _from = _from + (oldWidget.currentIndex - _from) * t;
      _fromIcon = oldWidget.currentIndex;
      Motion.play(context, _controller);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.icons.length == widget.labels.length);
    final scheme = Theme.of(context).colorScheme;
    final rise = widget.bubbleSize * 0.42;
    final off = widget.iconColor ?? scheme.onSurfaceVariant;
    return SizedBox(
      height: widget.height + rise,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / widget.icons.length;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final position = _position;
              final x = slot * (position + 0.5);
              final dive = _dive;
              final shownIcon = _controller.value < 0.45
                  ? _fromIcon
                  : widget.currentIndex;
              return ClipRect(
                clipper: const _WaterClipper(),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: x - widget.bubbleSize / 2,
                      top: dive * (widget.height * 0.95),
                      child: Container(
                        width: widget.bubbleSize,
                        height: widget.bubbleSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.bubbleColor ?? scheme.primary,
                        ),
                        child: Icon(
                          widget.icons[shownIcon],
                          color: widget.selectedIconColor ?? scheme.onPrimary,
                          size: 25,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: rise,
                      bottom: 0,
                      child: CustomPaint(
                        painter: _DipPainter(
                          x: x,
                          radius: widget.bubbleSize / 2 + 7,
                          depth: 1 - dive.clamp(0, 1) * 0.72,
                          color: widget.backgroundColor ?? scheme.surface,
                        ),
                      ),
                    ),
                    for (var i = 0; i < widget.icons.length; i++)
                      Positioned(
                        left: slot * i,
                        width: slot,
                        top: rise,
                        bottom: 0,
                        child: Semantics(
                          button: true,
                          selected: i == widget.currentIndex,
                          label: widget.labels[i],
                          excludeSemantics: true,
                          onTap: () => widget.onChanged(i),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onChanged(i),
                            child: Opacity(
                              // Icons duck out of the way of the dip.
                              opacity: ((i - position).abs() * 1.8 - 0.3).clamp(
                                0,
                                1,
                              ),
                              child: Icon(
                                widget.icons[i],
                                color: off,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Hides the bubble below the bar but lets it overshoot above.
class _WaterClipper extends CustomClipper<Rect> {
  const _WaterClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -40, size.width, size.height);

  @override
  bool shouldReclip(_WaterClipper oldClipper) => false;
}

class _DipPainter extends CustomPainter {
  _DipPainter({
    required this.x,
    required this.radius,
    required this.depth,
    required this.color,
  });

  final double x;
  final double radius;
  final double depth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final d = radius * 1.12 * depth;
    final shoulder = radius * 1.75;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(math.min(x - shoulder, size.width), 0)
      ..cubicTo(x - radius * 0.95, 0, x - radius * 1.02, d, x, d)
      ..cubicTo(x + radius * 1.02, d, x + radius * 0.95, 0, x + shoulder, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DipPainter old) =>
      old.x != x ||
      old.depth != depth ||
      old.color != color ||
      old.radius != radius;
}
