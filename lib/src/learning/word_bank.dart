import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Word tiles that fly up into a sentence and back to their places.
class WordBank extends StatelessWidget {
  /// Creates a word bank.
  const WordBank({
    super.key,
    required this.words,
    required this.sentence,
    required this.onChanged,
    this.lines = 2,
    this.tileHeight = 46,
    this.gap = 8,
    this.radius = 13,
    this.textStyle,
    this.tileColor,
    this.lineColor,
    this.spring,
  });

  /// Words on offer. Each keeps its place in the bank.
  final List<String> words;

  /// Indexes of the chosen words, in sentence order.
  final List<int> sentence;

  /// Called with the new sentence when a tile is tapped.
  final ValueChanged<List<int>> onChanged;

  /// Ruled lines in the answer area. Grows if the sentence needs more.
  final int lines;

  /// Tile height.
  final double tileHeight;

  /// Space between tiles.
  final double gap;

  /// Corner radius of a tile.
  final double radius;

  /// Text style of the tiles.
  final TextStyle? textStyle;

  /// Tile colour. Defaults to surface.
  final Color? tileColor;

  /// Colour of the ruled lines and empty places.
  final Color? lineColor;

  /// Spring of the flight. Defaults to a lively one.
  final SpringDescription? spring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = DefaultTextStyle.of(context).style
        .merge(const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))
        .merge(textStyle)
        .copyWith(height: 1.2);
    final scaler = MediaQuery.textScalerOf(context);
    final tile = math.max(44.0, scaler.scale(tileHeight / 1.1) * 1.1);
    final rule = lineColor ?? scheme.onSurface.withValues(alpha: 0.15);
    return LayoutBuilder(
      builder: (context, box) {
        final widths = [
          for (final word in words)
            () {
              final p = TextPainter(
                text: TextSpan(text: word, style: style),
                textDirection: TextDirection.ltr,
                textScaler: scaler,
              )..layout();
              final w = math.min(box.maxWidth, p.width + 30).ceilToDouble();
              p.dispose();
              return math.max(44.0, w);
            }(),
        ];
        // Same flow rules for both areas.
        (Map<int, Offset>, int) flow(Iterable<int> order, double pitch) {
          final spots = <int, Offset>{};
          var x = 0.0;
          var line = 0;
          for (final i in order) {
            if (x > 0 && x + widths[i] > box.maxWidth) {
              x = 0;
              line++;
            }
            spots[i] = Offset(x, line * pitch);
            x += widths[i] + gap;
          }
          return (spots, line + 1);
        }

        final pitch = tile + 12;
        final (answer, used) = flow(sentence, pitch);
        final (bank, rows) = flow(Iterable.generate(words.length), tile + gap);
        final ruled = math.max(lines, sentence.isEmpty ? 0 : used);
        final bankTop = ruled * pitch + 22;
        return AnimatedContainer(
          duration: Motion.duration(context, const Duration(milliseconds: 260)),
          curve: MotionCurves.enter,
          height: bankTop + rows * (tile + gap) - gap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 1; i <= ruled; i++)
                Positioned(
                  left: 0,
                  right: 0,
                  top: i * pitch - 5,
                  height: 2,
                  child: ColoredBox(color: rule),
                ),
              for (final (i, spot) in bank.entries.map((e) => (e.key, e.value)))
                Positioned(
                  left: spot.dx,
                  top: bankTop + spot.dy,
                  width: widths[i],
                  height: tile,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: rule.withValues(alpha: rule.a * 0.6),
                      borderRadius: BorderRadius.circular(radius),
                    ),
                  ),
                ),
              // Tiles in the sentence are listed last, so they fly on top.
              for (final i in [
                for (var i = 0; i < words.length; i++)
                  if (!sentence.contains(i)) i,
                ...sentence,
              ])
                Positioned(
                  key: ValueKey(i),
                  left: 0,
                  top: 0,
                  width: widths[i],
                  height: tile,
                  child: SpringOffsetBuilder(
                    value: answer[i] ?? bank[i]! + Offset(0, bankTop),
                    spring: spring ?? MotionSprings.snappy,
                    builder: (context, at, child) =>
                        Transform.translate(offset: at, child: child),
                    child: _Tile(
                      word: words[i],
                      used: answer.containsKey(i),
                      style: style.copyWith(color: scheme.onSurface),
                      color: tileColor ?? scheme.surface,
                      radius: radius,
                      onTap: () => onChanged(
                        sentence.contains(i)
                            ? [
                                for (final s in sentence)
                                  if (s != i) s,
                              ]
                            : [...sentence, i],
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
}

class _Tile extends StatefulWidget {
  const _Tile({
    required this.word,
    required this.used,
    required this.style,
    required this.color,
    required this.radius,
    required this.onTap,
  });
  final String word;
  final bool used;
  final TextStyle style;
  final Color color;
  final double radius;
  final VoidCallback onTap;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.word,
    value: widget.used ? 'In the sentence' : 'In the word bank',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: SpringBuilder(
        value: _down ? 1 : 0,
        builder: (context, press, _) => Transform.translate(
          // The key travels down into its edge.
          offset: Offset(0, 3 * press),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: Color.lerp(widget.color, Colors.black, 0.2)!,
                  offset: Offset(0, 3 * (1 - press).clamp(0, 1.4)),
                ),
              ],
            ),
            child: Center(
              child: Text(widget.word, maxLines: 1, style: widget.style),
            ),
          ),
        ),
      ),
    ),
  );
}
