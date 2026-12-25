import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Long text that opens and closes with a dissolving lower edge.
class ReadMoreText extends StatefulWidget {
  /// Creates collapsible text.
  const ReadMoreText(
    this.text, {
    super.key,
    this.collapsedLines = 3,
    this.style,
    this.moreLabel = 'Read more',
    this.lessLabel = 'Show less',
    this.actionColor,
    this.duration = const Duration(milliseconds: 480),
    this.curve = MotionCurves.move,
    this.onChanged,
  });

  /// The full text.
  final String text;

  /// Lines visible while collapsed.
  final int collapsedLines;

  /// Text style, merged with the ambient one.
  final TextStyle? style;

  /// Action label while collapsed.
  final String moreLabel;

  /// Action label while expanded.
  final String lessLabel;

  /// Action colour. Defaults to primary.
  final Color? actionColor;

  /// Length of the transition.
  final Duration duration;

  /// Easing of the transition.
  final Curve curve;

  /// Called with the new expanded state.
  final ValueChanged<bool>? onChanged;

  @override
  State<ReadMoreText> createState() => _ReadMoreTextState();
}

class _ReadMoreTextState extends State<ReadMoreText> {
  bool _expanded = false;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    widget.onChanged?.call(_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final action = widget.actionColor ?? Theme.of(context).colorScheme.primary;
    final time = Motion.duration(context, widget.duration);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final lines = painter.computeLineMetrics();
        final full = painter.height;
        final overflows = lines.length > widget.collapsedLines;
        final short = overflows
            ? lines
                  .take(widget.collapsedLines)
                  .fold(0.0, (sum, line) => sum + line.height)
            : full;
        painter.dispose();
        final text = Text(widget.text, style: style);
        if (!overflows) return text;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: _expanded ? 1 : 0),
              duration: time,
              curve: widget.curve,
              child: text,
              builder: (context, t, child) {
                final height = short + (full - short) * t;
                return SizedBox(
                  height: height,
                  width: box.maxWidth,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [1 - (style.fontSize ?? 14) * 2.2 / height, 1],
                      colors: [
                        const Color(0xFF000000),
                        Color.fromRGBO(0, 0, 0, t),
                      ],
                    ).createShader(rect),
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minHeight: full,
                        maxHeight: full,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
            ),
            TextButton(
              onPressed: _toggle,
              style: TextButton.styleFrom(
                foregroundColor: action,
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48),
                alignment: Alignment.centerLeft,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: time * 0.6,
                    child: Text(
                      _expanded ? widget.lessLabel : widget.moreLabel,
                      key: ValueKey(_expanded),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    duration: time,
                    curve: widget.curve,
                    turns: _expanded ? 0.5 : 0,
                    child: const Icon(Icons.expand_more_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
