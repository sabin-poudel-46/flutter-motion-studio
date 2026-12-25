import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Copies text and confirms it by folding the two sheets into a tick.
class CopyButton extends StatefulWidget {
  /// Creates a copy button for [text].
  const CopyButton({
    super.key,
    required this.text,
    this.label = 'Copy',
    this.copiedLabel = 'Copied',
    this.color,
    this.copiedColor = const Color(0xFF1C9A62),
    this.resetAfter = const Duration(milliseconds: 1800),
    this.duration = const Duration(milliseconds: 480),
    this.onCopied,
    this.onFailed,
  });

  /// Text placed on the clipboard.
  final String text;

  /// Label at rest. An empty string leaves only the icon.
  final String label;

  /// Label after copying.
  final String copiedLabel;

  /// Colour at rest. Defaults to the text colour.
  final Color? color;

  /// Colour after copying.
  final Color copiedColor;

  /// Time before returning to rest.
  final Duration resetAfter;

  /// Length of the morph.
  final Duration duration;

  /// Called once the text is on the clipboard.
  final VoidCallback? onCopied;

  /// Called with the reason when the platform refuses, as a browser can. The
  /// button then stays at rest.
  final ValueChanged<Object>? onFailed;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  bool _copied = false;
  Timer? _timer;

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
    } on PlatformException catch (e) {
      if (mounted) widget.onFailed?.call(e);
      return;
    }
    if (!mounted) return;
    widget.onCopied?.call();
    _timer?.cancel();
    setState(() => _copied = true);
    _timer = Timer(widget.resetAfter, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, widget.duration);
    final color = _copied
        ? widget.copiedColor
        : widget.color ?? scheme.onSurface;
    final label = _copied ? widget.copiedLabel : widget.label;
    return Semantics(
      button: true,
      liveRegion: _copied,
      label: label.isEmpty ? 'Copy' : label,
      excludeSemantics: true,
      onTap: _copy,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _copy,
        child: AnimatedContainer(
          duration: time,
          curve: MotionCurves.enter,
          height: 48,
          constraints: const BoxConstraints(minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: _copied ? 0.12 : 0.07),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: time * 0.6,
                builder: (context, tint, _) => TweenAnimationBuilder<double>(
                  tween: Tween(end: _copied ? 1 : 0),
                  duration: time,
                  builder: (context, t, _) => CustomPaint(
                    size: const Size.square(20),
                    painter: _SheetsPainter(t, tint!),
                  ),
                ),
              ),
              if (label.isNotEmpty)
                MotionSize(
                  duration: time * 0.7,
                  curve: MotionCurves.enter,
                  alignment: Alignment.centerLeft,
                  child: AnimatedSwitcher(
                    duration: time * 0.7,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        for (final child in previous)
                          Positioned(left: 0, child: child),
                        ?current,
                      ],
                    ),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.5),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Padding(
                      key: ValueKey(label),
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetsPainter extends CustomPainter {
  _SheetsPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    // The sheets slide together, shrink away, and leave a tick behind.
    final merge = const Interval(0, 0.35, curve: Curves.easeInOut).transform(t);
    final gone = const Interval(0.25, 0.5, curve: Curves.easeIn).transform(t);
    final tick = const Interval(
      0.42,
      1,
      curve: Curves.easeOutCubic,
    ).transform(t);
    if (gone < 1) {
      final side = u * 0.56 * (1 - gone);
      final slide = u * 0.15 * (1 - merge);
      final center = size.center(Offset.zero);
      Rect sheet(double d) => Rect.fromCenter(
        center: center.translate(d, d),
        width: side,
        height: side,
      );
      final back = RRect.fromRectAndRadius(
        sheet(-slide),
        Radius.circular(u * 0.13),
      );
      final front = RRect.fromRectAndRadius(
        sheet(slide),
        Radius.circular(u * 0.13),
      );
      canvas
        ..save()
        ..clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect((Offset.zero & size).inflate(4))
            ..addRRect(front.inflate(u * 0.07)),
        )
        ..drawRRect(back, paint)
        ..restore()
        ..drawRRect(front, paint);
    }
    if (tick > 0) {
      final path = Path()
        ..moveTo(u * 0.17, u * 0.54)
        ..lineTo(u * 0.41, u * 0.76)
        ..lineTo(u * 0.84, u * 0.27);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * tick),
        paint..strokeWidth = u * 0.12,
      );
    }
  }

  @override
  bool shouldRepaint(_SheetsPainter old) => old.t != t || old.color != color;
}
