import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A settings row that opens into its options, one row at a time.
class ExpandableTile extends StatefulWidget {
  /// Creates an expandable section.
  const ExpandableTile({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.initiallyExpanded = false,
    this.onChanged,
    this.duration = const Duration(milliseconds: 520),
    this.color,
    this.expandedColor,
    this.radius = 18,
  });

  /// Header text.
  final String title;

  /// Rows revealed on expansion.
  final List<Widget> children;

  /// Secondary header text.
  final String? subtitle;

  /// Widget before the title.
  final Widget? leading;

  /// Whether to start open.
  final bool initiallyExpanded;

  /// Called with the new state.
  final ValueChanged<bool>? onChanged;

  /// Time to open.
  final Duration duration;

  /// Background while closed.
  final Color? color;

  /// Background while open.
  final Color? expandedColor;

  /// Corner radius.
  final double radius;

  @override
  State<ExpandableTile> createState() => _ExpandableTileState();
}

class _ExpandableTileState extends State<ExpandableTile>
    with SingleTickerProviderStateMixin {
  late bool _open = widget.initiallyExpanded;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.duration * 0.7,
    value: _open ? 1 : 0,
  );

  void _toggle() {
    setState(() => _open = !_open);
    if (Motion.reduced(context)) {
      _controller.value = _open ? 1 : 0;
    } else {
      _open ? _controller.forward() : _controller.reverse();
    }
    widget.onChanged?.call(_open);
  }

  @override
  void didUpdateWidget(ExpandableTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller
      ..duration = widget.duration
      ..reverseDuration = widget.duration * 0.7;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final closed = widget.color ?? scheme.surface;
    final open = widget.expandedColor ?? scheme.surfaceContainerHigh;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final size = MotionCurves.move.transform(t);
        return Material(
          color: Color.lerp(closed, open, size),
          borderRadius: BorderRadius.circular(widget.radius),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                expanded: _open,
                child: InkWell(
                  onTap: _toggle,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        if (widget.leading != null) ...[
                          widget.leading!,
                          const SizedBox(width: 14),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurface,
                                ),
                              ),
                              if (widget.subtitle != null)
                                Text(
                                  widget.subtitle!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        CustomPaint(
                          size: const Size(16, 9),
                          painter: _ChevronPainter(
                            size,
                            scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (t > 0)
                ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: size,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                      child: Column(
                        children: [
                          for (final (i, child) in widget.children.indexed)
                            _reveal(i, t, child),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _reveal(int index, double t, Widget child) {
    final start = 0.2 + 0.35 * index / math.max(1, widget.children.length);
    final p = Interval(
      start,
      start + 0.45,
      curve: MotionCurves.enter,
    ).transform(t);
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, -14 * (1 - p)),
        child: child,
      ),
    );
  }
}

/// A chevron that flattens through a line before pointing the other way.
class _ChevronPainter extends CustomPainter {
  _ChevronPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height * t;
    final high = size.height * (1 - t);
    canvas.drawPath(
      Path()
        ..moveTo(1, low)
        ..lineTo(size.width / 2, high)
        ..lineTo(size.width - 1, low),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => old.t != t || old.color != color;
}
