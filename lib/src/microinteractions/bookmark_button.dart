import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Bookmark whose ribbon drops in and unfurls its tail.
class BookmarkButton extends StatefulWidget {
  /// Creates a bookmark button.
  const BookmarkButton({
    super.key,
    required this.saved,
    required this.onChanged,
    this.size = 40,
    this.color,
    this.idleColor,
    this.duration = const Duration(milliseconds: 720),
    this.semanticLabel = 'Bookmark',
  });

  /// Whether the item is saved.
  final bool saved;

  /// Called with the requested state.
  final ValueChanged<bool> onChanged;

  /// Icon size.
  final double size;

  /// Filled colour. Defaults to primary.
  final Color? color;

  /// Outline colour.
  final Color? idleColor;

  /// Length of the saving sequence.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.duration * 0.35,
    value: widget.saved ? 1 : 0,
  );

  @override
  void didUpdateWidget(BookmarkButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.saved == widget.saved) return;
    if (Motion.reduced(context)) {
      _controller.value = widget.saved ? 1 : 0;
    } else {
      widget.saved ? _controller.forward(from: 0) : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      toggled: widget.saved,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onChanged(!widget.saved),
        child: SizedBox.square(
          dimension: math.max(48, widget.size * 1.2),
          child: Center(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _RibbonPainter(
                _controller,
                widget.color ?? scheme.primary,
                widget.idleColor ?? scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.controller, this.color, this.idle)
    : super(repaint: controller);

  final AnimationController controller;
  final Color color;
  final Color idle;

  @override
  void paint(Canvas canvas, Size size) {
    final t = controller.value;
    final s = size.shortestSide;
    final closing = controller.status == AnimationStatus.reverse;
    final left = size.width / 2 - s * 0.29;
    final right = size.width / 2 + s * 0.29;
    final top = size.height / 2 - s * 0.42;
    final height = s * 0.84;

    Path ribbon(double length, double notch) {
      final bottom = top + height * length;
      final r = Radius.circular(s * 0.1);
      return Path()
        ..moveTo(left, top + s * 0.1)
        ..arcToPoint(Offset(left + s * 0.1, top), radius: r)
        ..lineTo(right - s * 0.1, top)
        ..arcToPoint(Offset(right, top + s * 0.1), radius: r)
        ..lineTo(right, bottom)
        ..lineTo(size.width / 2, bottom - s * 0.2 * notch)
        ..lineTo(left, bottom)
        ..close();
    }

    // The outline ducks as the ribbon falls through it.
    final dip = closing
        ? 0.0
        : math.sin(const Interval(0, 0.5).transform(t) * math.pi) * s * 0.07;
    canvas.translate(0, dip);
    final fall = closing
        ? Curves.easeIn.transform(t)
        : const Interval(0.08, 0.5, curve: Curves.easeInOutCubic).transform(t);
    if (fall < 1) {
      canvas.drawPath(
        ribbon(1, 1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.075
          ..strokeJoin = StrokeJoin.round
          ..color = idle,
      );
    }
    if (fall <= 0) return;
    // The tail overshoots its cut before settling into the swallowtail.
    final notch = closing
        ? 1.0
        : const Interval(
            0.34,
            1,
            curve: SpringCurve(damping: 0.32),
          ).transform(t);
    final stretch = closing
        ? 1.0
        : 1 + math.sin(const Interval(0.35, 0.75).transform(t) * math.pi) * 0.1;
    canvas.drawPath(
      ribbon(math.max(0.13, fall * stretch), notch * fall),
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      ribbon(math.max(0.13, fall * stretch), notch * fall),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s * 0.075,
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.color != color || old.idle != idle;
}
