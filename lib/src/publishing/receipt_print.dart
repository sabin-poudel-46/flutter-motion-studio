import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// One line on a [ReceiptPrint].
class ReceiptLine {
  /// Creates a line.
  const ReceiptLine(this.label, this.value, {this.strong = false});

  /// Left side.
  final String label;

  /// Right side.
  final String value;

  /// Whether the line is set in bold, as for a total.
  final bool strong;
}

/// A receipt fed out of a slot line by line, the way small printers do.
class ReceiptPrint extends StatefulWidget {
  /// Creates a receipt.
  const ReceiptPrint({
    super.key,
    required this.printed,
    required this.title,
    required this.lines,
    this.footer,
    this.width = 250,
    this.lineHeight = 32,
    this.paperColor = const Color(0xFFFFFDF6),
    this.inkColor = const Color(0xFF26222E),
    this.slotColor = const Color(0xFF2B2636),
    this.perLine = const Duration(milliseconds: 190),
    this.onPrinted,
  });

  /// Whether the receipt is out. Set it once the payment is confirmed.
  final bool printed;

  /// Heading.
  final String title;

  /// Lines from top to bottom.
  final List<ReceiptLine> lines;

  /// Shown under the lines.
  final Widget? footer;

  /// Width of the paper.
  final double width;

  /// Height of a line.
  final double lineHeight;

  /// Paper colour.
  final Color paperColor;

  /// Text colour.
  final Color inkColor;

  /// Colour of the slot.
  final Color slotColor;

  /// Time to feed one line.
  final Duration perLine;

  /// Called when the whole receipt is out.
  final VoidCallback? onPrinted;

  @override
  State<ReceiptPrint> createState() => _ReceiptPrintState();
}

class _ReceiptPrintState extends State<ReceiptPrint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _feed =
      AnimationController(vsync: this, value: widget.printed ? 1 : 0)
        ..addStatusListener((s) {
          if (s.isCompleted) Motion.report(widget.onPrinted);
        });

  // The heading takes two feeds and the footer two.
  int get _steps => widget.lines.length + 4;

  void _time() {
    _feed
      ..duration = widget.perLine * _steps
      ..reverseDuration = const Duration(milliseconds: 320);
  }

  @override
  void initState() {
    super.initState();
    _time();
  }

  @override
  void didUpdateWidget(ReceiptPrint oldWidget) {
    super.didUpdateWidget(oldWidget);
    _time();
    if (oldWidget.printed != widget.printed) {
      Motion.drive(context, _feed, widget.printed ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  /// Runs, stops for the print head, runs again.
  double _jerk(double t) {
    if (t <= 0 || t >= 1 || _feed.status == AnimationStatus.reverse) return t;
    final at = t * _steps;
    final whole = at.floorToDouble();
    final part = Curves.easeInOutCubic.transform(
      ((at - whole) / 0.7).clamp(0, 1),
    );
    return (whole + part) / _steps;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final row = widget.lineHeight * math.max(1, scaler.scale(14) / 14);
    final style = TextStyle(fontSize: 14, height: 1.2, color: widget.inkColor);
    final paper = MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: CustomPaint(
        painter: _PaperPainter(widget.paperColor),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: row * 1.4,
                child: Center(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              for (final line in widget.lines)
                SizedBox(
                  height: row,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style.copyWith(
                            fontWeight: line.strong
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        line.value,
                        style: style.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontWeight: line.strong
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              if (widget.footer != null)
                DefaultTextStyle.merge(
                  style: style,
                  textAlign: TextAlign.center,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: widget.footer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return SizedBox(
      width: widget.width + 28,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: ClipRect(
              child: ExcludeSemantics(
                excluding: !widget.printed,
                child: AnimatedBuilder(
                  animation: _feed,
                  builder: (context, child) => FractionalTranslation(
                    translation: Offset(0, _jerk(_feed.value) - 1),
                    child: child,
                  ),
                  child: RepaintBoundary(child: paper),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(double.infinity, 30),
                painter: _SlotPainter(widget.slotColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paper with a torn lower edge.
class _PaperPainter extends CustomPainter {
  _PaperPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const tooth = 9.0;
    final n = (size.width / tooth).round();
    final each = size.width / n;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 6);
    for (var i = n; i > 0; i--) {
      path
        ..lineTo((i - 0.5) * each, size.height)
        ..lineTo((i - 1) * each, size.height - 6);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.color != color;
}

class _SlotPainter extends CustomPainter {
  _SlotPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 16.0;
    canvas
      // The slot shades the paper right under it.
      ..drawRect(
        Rect.fromLTWH(14, bar - 2, size.width - 28, 14),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x40000000), Color(0x00000000)],
          ).createShader(const Rect.fromLTWH(0, bar - 2, 1, 14)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, bar),
          const Radius.circular(8),
        ),
        Paint()..color = color,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(10, 7, size.width - 20, 3),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.5),
      );
  }

  @override
  bool shouldRepaint(_SlotPainter old) => old.color != color;
}
