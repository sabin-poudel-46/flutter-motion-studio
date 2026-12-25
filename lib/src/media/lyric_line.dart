import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A word with the time it is sung.
class LyricWord {
  /// Creates a timed word.
  const LyricWord(this.text, this.start, this.end);

  /// The word.
  final String text;

  /// When it begins.
  final Duration start;

  /// When it ends.
  final Duration end;
}

/// Lyrics or captions that fill in time with the voice.
///
/// Players report their position a few times a second; [LyricLine] glides
/// between those updates, so the fill never steps.
class LyricLine extends StatelessWidget {
  /// Creates a timed line.
  const LyricLine({
    super.key,
    required this.words,
    required this.position,
    this.updateInterval = const Duration(milliseconds: 250),
    this.style,
    this.color,
    this.activeColor,
    this.lift = 5,
    this.alignment = WrapAlignment.start,
  });

  /// Timed words in order.
  final List<LyricWord> words;

  /// Current playback position.
  final Duration position;

  /// How often [position] changes. Used to glide to the next value.
  final Duration updateInterval;

  /// Text style.
  final TextStyle? style;

  /// Colour of words not yet sung.
  final Color? color;

  /// Colour of sung words.
  final Color? activeColor;

  /// How far a word rises while it is sung.
  final double lift;

  /// Alignment of wrapped lines.
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = DefaultTextStyle.of(context).style
        .merge(
          const TextStyle(
            fontSize: 34,
            height: 1.25,
            letterSpacing: -0.8,
            fontWeight: FontWeight.w800,
          ),
        )
        .merge(style);
    final idle = color ?? scheme.onSurface.withValues(alpha: 0.32);
    final sung = activeColor ?? scheme.onSurface;
    return Semantics(
      label: [for (final w in words) w.text].join(' '),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: position.inMicroseconds.toDouble()),
        duration: Motion.duration(context, updateInterval),
        builder: (context, now, _) => Wrap(
          alignment: alignment,
          children: [
            for (final (i, word) in words.indexed)
              _word(
                word,
                i == words.length - 1 ? word.text : '${word.text} ',
                now,
                base,
                idle,
                sung,
              ),
          ],
        ),
      ),
    );
  }

  Widget _word(
    LyricWord word,
    String text,
    double now,
    TextStyle base,
    Color idle,
    Color sung,
  ) {
    final start = word.start.inMicroseconds;
    final length = math.max(1, word.end.inMicroseconds - start);
    final fill = ((now - start) / length).clamp(0.0, 1.0);
    // Rises a touch early and comes back down after the word is over.
    double ease(double x) => Curves.easeInOut.transform(x.clamp(0.0, 1.0));
    final up = ease((now - start + 120000) / 200000);
    final down = ease((now - word.end.inMicroseconds) / 420000);
    return Transform.translate(
      offset: Offset(0, -lift * (up - down)),
      child: Stack(
        children: [
          Text(text, style: base.copyWith(color: idle)),
          if (fill > 0)
            Positioned.fill(
              child: ClipRect(
                clipper: _FillClipper(fill),
                child: Text(
                  text,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: base.copyWith(color: sung),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FillClipper extends CustomClipper<Rect> {
  const _FillClipper(this.fill);
  final double fill;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-2, -4, -2 + (size.width + 4) * fill, size.height + 4);

  @override
  bool shouldReclip(_FillClipper old) => old.fill != fill;
}
