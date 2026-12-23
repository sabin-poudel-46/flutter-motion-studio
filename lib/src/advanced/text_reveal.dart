import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Ways in which [TextReveal] can bring text on screen.
enum TextRevealStyle {
  /// Letters climb out from behind the baseline.
  rise,

  /// Letters condense out of a blur.
  focus,

  /// Letters swing down from a hinge along their top edge.
  hinge,
}

/// Headline that assembles itself letter by letter.
///
/// Words never break across lines while animating, and screen readers get the
/// whole sentence at once.
class TextReveal extends StatefulWidget {
  /// Creates a text reveal.
  const TextReveal(
    this.text, {
    super.key,
    this.style,
    this.reveal = TextRevealStyle.rise,
    this.letterDuration = const Duration(milliseconds: 620),
    this.stagger = const Duration(milliseconds: 26),
    this.curve = MotionCurves.enter,
    this.alignment = WrapAlignment.start,
    this.visible = true,
    this.onCompleted,
  });

  /// Text to reveal. Line breaks are honoured.
  final String text;

  /// Text style.
  final TextStyle? style;

  /// Reveal style.
  final TextRevealStyle reveal;

  /// Time for one letter.
  final Duration letterDuration;

  /// Delay between letters.
  final Duration stagger;

  /// Easing of each letter.
  final Curve curve;

  /// Line alignment.
  final WrapAlignment alignment;

  /// Set to false to send the text back out.
  final bool visible;

  /// Called when the last letter has settled.
  final VoidCallback? onCompleted;

  @override
  State<TextReveal> createState() => _TextRevealState();
}

class _TextRevealState extends State<TextReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _total)
        ..addStatusListener((status) {
          if (status.isCompleted) Motion.report(widget.onCompleted);
        });
  bool _started = false;

  Duration get _total =>
      widget.letterDuration +
      widget.stagger * math.max(0, widget.text.characters.length - 1);

  void _sync() {
    if (Motion.reduced(context)) {
      _controller.value = widget.visible ? 1 : 0;
    } else {
      widget.visible ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _sync();
  }

  @override
  void didUpdateWidget(TextReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = _total;
    if (oldWidget.text != widget.text || oldWidget.reveal != widget.reveal) {
      _controller.value = 0;
      _sync();
    } else if (oldWidget.visible != widget.visible) {
      _sync();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final total = _total.inMicroseconds;
    var index = 0;
    return Semantics(
      label: widget.text,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            index = 0;
            final now = _controller.value * total;
            Widget letter(String char) {
              final start = widget.stagger.inMicroseconds * index++;
              final raw = ((now - start) / widget.letterDuration.inMicroseconds)
                  .clamp(0.0, 1.0);
              return _Letter(
                char: char,
                style: style,
                t: widget.curve.transform(raw),
                reveal: widget.reveal,
              );
            }

            final lines = [
              for (final line in widget.text.split('\n')) line.split(' '),
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: switch (widget.alignment) {
                WrapAlignment.center => CrossAxisAlignment.center,
                WrapAlignment.end => CrossAxisAlignment.end,
                _ => CrossAxisAlignment.start,
              },
              children: [
                for (final words in lines)
                  Wrap(
                    alignment: widget.alignment,
                    children: [
                      for (final (i, word) in words.indexed)
                        // A word wider than the line shrinks to fit it.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final char in word.characters) letter(char),
                              if (i < words.length - 1) letter(' '),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({
    required this.char,
    required this.style,
    required this.t,
    required this.reveal,
  });

  final String char;
  final TextStyle style;
  final double t;
  final TextRevealStyle reveal;

  @override
  Widget build(BuildContext context) {
    final text = Text(char, style: style);
    if (t >= 1) return text;
    final size = style.fontSize ?? 14;
    switch (reveal) {
      case TextRevealStyle.rise:
        return ClipRect(
          clipper: const _BaselineClipper(),
          child: FractionalTranslation(
            translation: Offset(0, 1.05 * (1 - t)),
            child: Transform.rotate(
              angle: 0.14 * (1 - t),
              alignment: Alignment.bottomLeft,
              child: text,
            ),
          ),
        );
      case TextRevealStyle.focus:
        final sigma = size * 0.28 * (1 - t);
        return Opacity(
          opacity: t,
          child: ImageFiltered(
            enabled: sigma > 0.1,
            imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: Transform.scale(scale: 1 + 0.35 * (1 - t), child: text),
          ),
        );
      case TextRevealStyle.hinge:
        return Opacity(
          opacity: (t * 2).clamp(0, 1),
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.006)
              ..rotateX(math.pi / 2 * (1 - t)),
            child: text,
          ),
        );
    }
  }
}

/// Clips only the bottom, leaving room for overhanging glyphs on the sides.
class _BaselineClipper extends CustomClipper<Rect> {
  const _BaselineClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -size.height,
    -size.height,
    size.width * 2 + size.height,
    size.height,
  );

  @override
  bool shouldReclip(_BaselineClipper old) => false;
}
