import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One chapter on a [ChapterScrubber].
class ChapterSpan {
  /// Creates a chapter.
  const ChapterSpan(this.title, this.length);

  /// Chapter title.
  final String title;

  /// Length in any unit, such as words or pages.
  final double length;
}

/// The whole book as one line, each chapter as long as it really is. Touch it
/// and the chapters under your finger rise and name themselves.
class ChapterScrubber extends StatefulWidget {
  /// Creates a scrubber.
  const ChapterScrubber({
    super.key,
    required this.chapters,
    required this.position,
    required this.onChanged,
    this.onChangeEnd,
    this.barHeight = 8,
    this.swell = 22,
    this.gap = 3,
    this.color,
    this.trackColor,
    this.titleStyle,
    this.semanticLabel = 'Reading position',
  });

  /// Chapters in order.
  final List<ChapterSpan> chapters;

  /// Reading position in the whole book, from 0 to 1.
  final double position;

  /// Called while dragging.
  final ValueChanged<double> onChanged;

  /// Called with the position where the finger was lifted.
  final ValueChanged<double>? onChangeEnd;

  /// Height of the line at rest.
  final double barHeight;

  /// Extra height right under the finger.
  final double swell;

  /// Space between chapters.
  final double gap;

  /// Colour of what has been read. Defaults to primary.
  final Color? color;

  /// Colour of what is left.
  final Color? trackColor;

  /// Style of the chapter title.
  final TextStyle? titleStyle;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<ChapterScrubber> createState() => _ChapterScrubberState();
}

class _ChapterScrubberState extends State<ChapterScrubber> {
  bool _held = false;
  // Where the finger is; the parent may not have rebuilt by the time it lifts.
  double _last = 0;

  double get _total =>
      math.max(1e-9, widget.chapters.fold(0, (sum, c) => sum + c.length));

  int _chapterAt(double position) {
    var end = 0.0;
    for (final (i, c) in widget.chapters.indexed) {
      end += c.length / _total;
      if (position < end - 1e-9) return i;
    }
    return widget.chapters.length - 1;
  }

  void _to(double x, double width) {
    _last = (x / math.max(1, width)).clamp(0.0, 1.0);
    widget.onChanged(_last);
  }

  void _lift() {
    if (!_held) return;
    setState(() => _held = false);
    widget.onChangeEnd?.call(_last);
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.chapters.isNotEmpty, 'A book needs a chapter');
    final scheme = Theme.of(context).colorScheme;
    final now = _chapterAt(widget.position);
    String say(double p) =>
        '${widget.chapters[_chapterAt(p)].title}, ${(p * 100).round()}%';
    final up = math.min(1.0, widget.position + 0.05);
    final down = math.max(0.0, widget.position - 0.05);
    final style = TextStyle(
      fontSize: 15,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ).merge(widget.titleStyle);
    final room = widget.barHeight + widget.swell;
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: say(widget.position),
      increasedValue: say(up),
      decreasedValue: say(down),
      onIncrease: () => widget.onChanged(up),
      onDecrease: () => widget.onChanged(down),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SpringBuilder(
            value: _held ? 1 : 0,
            builder: (context, held, child) => Transform.translate(
              offset: Offset(0, 4 * (1 - held)),
              child: child,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.duration(
                      context,
                      const Duration(milliseconds: 220),
                    ),
                    layoutBuilder: (child, others) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...others, ?child],
                    ),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: a.drive(
                          Tween(begin: const Offset(0, 0.45), end: Offset.zero),
                        ),
                        child: child,
                      ),
                    ),
                    child: Text(
                      widget.chapters[now].title,
                      key: ValueKey(now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${(widget.position * 100).round()}%',
                  style: style.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: (d) {
                setState(() => _held = true);
                _to(d.localPosition.dx, box.maxWidth);
              },
              onHorizontalDragUpdate: (d) =>
                  _to(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _lift(),
              onHorizontalDragCancel: _lift,
              child: SizedBox(
                height: math.max(44, room + 12),
                child: SpringBuilder(
                  value: _held ? 1 : 0,
                  spring: _held ? MotionSprings.bouncy : MotionSprings.smooth,
                  builder: (context, held, _) => SpringBuilder(
                    value: widget.position,
                    spring: MotionSprings.snappy,
                    builder: (context, position, _) => CustomPaint(
                      painter: _ScrubPainter(
                        chapters: widget.chapters,
                        total: _total,
                        position: position.clamp(0, 1),
                        held: held,
                        bar: widget.barHeight,
                        swell: widget.swell,
                        gap: widget.gap,
                        color: widget.color ?? scheme.primary,
                        track:
                            widget.trackColor ??
                            scheme.onSurface.withValues(alpha: 0.16),
                        knob: scheme.surface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrubPainter extends CustomPainter {
  _ScrubPainter({
    required this.chapters,
    required this.total,
    required this.position,
    required this.held,
    required this.bar,
    required this.swell,
    required this.gap,
    required this.color,
    required this.track,
    required this.knob,
  });

  final List<ChapterSpan> chapters;
  final double total;
  final double position;
  final double held;
  final double bar;
  final double swell;
  final double gap;
  final Color color;
  final Color track;
  final Color knob;

  @override
  void paint(Canvas canvas, Size size) {
    final floor = size.height / 2 + (bar + swell) / 2;
    final touch = size.width * position;
    double tall(double x) {
      final d = (x - touch) / (size.width * 0.11);
      return bar + swell * held * math.exp(-d * d);
    }

    var start = 0.0;
    final read = Path();
    final rest = Path();
    for (final (i, c) in chapters.indexed) {
      final end = start + c.length / total * size.width;
      final l = start + (i == 0 ? 0 : gap / 2);
      final r = end - (i == chapters.length - 1 ? 0 : gap / 2);
      start = end;
      if (r - l < 0.5) continue;
      // The top follows the swell, so long chapters bend instead of stepping.
      final corner = math.min(bar / 2, (r - l) / 2);
      final shape = Path()
        ..moveTo(l, floor - corner)
        ..lineTo(l, floor - tall(l) + corner)
        ..quadraticBezierTo(l, floor - tall(l), l + corner, floor - tall(l));
      final steps = math.max(1, ((r - l) / 4).ceil());
      for (var s = 1; s < steps; s++) {
        final x = l + corner + (r - l - 2 * corner) * s / steps;
        shape.lineTo(x, floor - tall(x));
      }
      shape
        ..lineTo(r - corner, floor - tall(r))
        ..quadraticBezierTo(r, floor - tall(r), r, floor - tall(r) + corner)
        ..lineTo(r, floor - corner)
        ..quadraticBezierTo(r, floor, r - corner, floor)
        ..lineTo(l + corner, floor)
        ..quadraticBezierTo(l, floor, l, floor - corner)
        ..close();
      if (l < touch) read.addPath(shape, Offset.zero);
      if (r > touch) rest.addPath(shape, Offset.zero);
    }
    canvas
      ..drawPath(rest, Paint()..color = track)
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, touch, size.height))
      ..drawPath(read, Paint()..color = color)
      ..restore();
    final h = tall(touch) + 6;
    final pin = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        touch.clamp(2.5, size.width - 2.5) - 2.5,
        floor - h + 3,
        touch.clamp(2.5, size.width - 2.5) + 2.5,
        floor + 3,
      ),
      const Radius.circular(3),
    );
    canvas
      ..drawRRect(pin.inflate(2), Paint()..color = knob)
      ..drawRRect(pin, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ScrubPainter old) => true;
}
