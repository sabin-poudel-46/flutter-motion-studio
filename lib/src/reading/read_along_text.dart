import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Prose that follows a voice: a soft bar glides from word to word, the
/// sentence being read is in full ink, and the page keeps up.
class ReadAlongText extends StatefulWidget {
  /// Creates text that follows along.
  const ReadAlongText({
    super.key,
    required this.text,
    required this.word,
    this.onWordTap,
    this.height,
    this.style,
    this.color,
    this.dim = 0.42,
    this.duration = const Duration(milliseconds: 190),
    this.graceWords = 6,
  });

  /// The text.
  final String text;

  /// Index of the word being spoken, or null before and after.
  final int? word;

  /// Called with the index of a tapped word.
  final ValueChanged<int>? onWordTap;

  /// Height of the window on the text. Null shows all of it.
  final double? height;

  /// Text style.
  final TextStyle? style;

  /// Colour of the bar behind the word. Defaults to primary.
  final Color? color;

  /// Strength of the sentences not being read.
  final double dim;

  /// Time to move to the next word.
  final Duration duration;

  /// Words to wait before scrolling again after the reader has scrolled.
  final int graceWords;

  @override
  State<ReadAlongText> createState() => _ReadAlongTextState();
}

class _ReadAlongTextState extends State<ReadAlongText>
    with TickerProviderStateMixin {
  late final AnimationController _step = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late final AnimationController _ink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  final ScrollController _scroll = ScrollController();

  late List<TextRange> _words = _find(widget.text, RegExp(r'\S+'));
  late List<TextRange> _sentences = _find(
    widget.text,
    RegExp(r'[^.!?…]+(?:[.!?…]+["”’)]*\s*|$)'),
  );
  TextPainter? _layout;
  Object? _made;
  int? _before;
  int? _wasIn;
  int _handsOffUntil = -1;

  static List<TextRange> _find(String s, RegExp r) => [
    for (final m in r.allMatches(s)) TextRange(start: m.start, end: m.end),
  ];

  int? _sentenceOf(int? word) {
    if (word == null || word < 0 || word >= _words.length) return null;
    final at = _words[word].start;
    final i = _sentences.indexWhere((s) => at >= s.start && at < s.end);
    return i < 0 ? null : i;
  }

  @override
  void didUpdateWidget(ReadAlongText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _words = _find(widget.text, RegExp(r'\S+'));
      _sentences = _find(
        widget.text,
        RegExp(r'[^.!?…]+(?:[.!?…]+["”’)]*\s*|$)'),
      );
      _handsOffUntil = -1;
    }
    _step.duration = widget.duration;
    if (oldWidget.word == widget.word) return;
    _before = oldWidget.word;
    Motion.play(context, _step);
    final was = _sentenceOf(oldWidget.word);
    if (was != _sentenceOf(widget.word)) {
      _wasIn = was;
      Motion.play(context, _ink);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _keepUp());
  }

  Rect? _box(int? word) {
    if (word == null || word < 0 || word >= _words.length) return null;
    final w = _words[word];
    final boxes = _layout!.getBoxesForSelection(
      TextSelection(baseOffset: w.start, extentOffset: w.end),
    );
    return boxes.isEmpty ? null : boxes.first.toRect();
  }

  void _keepUp() {
    if (!mounted || !_scroll.hasClients || widget.height == null) return;
    final word = widget.word;
    final box = _box(word);
    if (box == null || word! < _handsOffUntil) return;
    final goal = (box.center.dy - widget.height! * 0.4).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if ((goal - _scroll.offset).abs() < box.height * 0.5) return;
    if (Motion.reduced(context)) {
      _scroll.jumpTo(goal);
    } else {
      _scroll.animateTo(
        goal,
        duration: const Duration(milliseconds: 520),
        curve: MotionCurves.move,
      );
    }
  }

  void _tap(Offset p) {
    final at = _layout!.getPositionForOffset(p).offset;
    final i = _words.indexWhere((w) => at >= w.start && at <= w.end);
    if (i >= 0) widget.onWordTap?.call(i);
  }

  @override
  void dispose() {
    _step.dispose();
    _ink.dispose();
    _scroll.dispose();
    _layout?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    final ink = style.color ?? Theme.of(context).colorScheme.onSurface;
    final now = _sentenceOf(widget.word);
    final body = LayoutBuilder(
      builder: (context, box) {
        final key = (widget.text, style, scaler, box.maxWidth);
        if (_made != key) {
          _made = key;
          _layout?.dispose();
          _layout = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout(maxWidth: box.maxWidth);
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: widget.onWordTap == null
              ? null
              : (d) => _tap(d.localPosition),
          child: CustomPaint(
            painter: _BarPainter(
              _step,
              from: _box(_before),
              to: _box(widget.word),
              color: widget.color ?? Theme.of(context).colorScheme.primary,
            ),
            child: AnimatedBuilder(
              animation: _ink,
              builder: (context, _) {
                final t = Curves.easeOut.transform(_ink.value);
                return Text.rich(
                  TextSpan(
                    style: style,
                    children: [
                      for (final (i, s) in _sentences.indexed)
                        TextSpan(
                          text: s.textInside(widget.text),
                          style: TextStyle(
                            color: ink.withValues(
                              alpha: ink.a * _strength(i, now, t),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
    final height = widget.height;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: height == null
          ? body
          : SizedBox(
              height: height,
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: (n) {
                  if (n.dragDetails != null) {
                    _handsOffUntil = (widget.word ?? 0) + widget.graceWords;
                  }
                  return false;
                },
                child: SingleChildScrollView(controller: _scroll, child: body),
              ),
            ),
    );
  }

  /// With nothing being read, everything is in full ink.
  double _strength(int i, int? now, double t) {
    double at(int? sentence) =>
        sentence == null || sentence == i ? 1 : widget.dim;
    final from = at(_ink.isCompleted ? now : _wasIn);
    return from + (at(now) - from) * t;
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.step, {this.from, this.to, required this.color})
    : super(repaint: step);
  final Animation<double> step;
  final Rect? from;
  final Rect? to;
  final Color color;

  void _bar(Canvas canvas, Rect r, double strength) {
    if (strength <= 0 || r.width <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          r.left - 4,
          r.top + r.height * 0.06,
          r.right + 4,
          r.bottom - r.height * 0.02,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = color.withValues(alpha: 0.2 * strength),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = MotionCurves.enter.transform(step.value);
    final a = from;
    final b = to;
    if (a != null && b != null && (a.center.dy - b.center.dy).abs() < 2) {
      _bar(canvas, Rect.lerp(a, b, t)!, 1);
      return;
    }
    // To another line: leaves at the end of one, grows at the start of the next.
    if (a != null && step.value < 1) {
      _bar(
        canvas,
        Rect.fromLTRB(a.left + a.width * t, a.top, a.right, a.bottom),
        1 - t,
      );
    }
    if (b != null) {
      _bar(
        canvas,
        Rect.fromLTRB(b.left, b.top, b.left + b.width * t, b.bottom),
        t,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.from != from || old.to != to || old.color != color;
}
