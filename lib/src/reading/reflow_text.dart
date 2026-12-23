import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Text whose words travel to their new places when its size, spacing or width
/// changes, so the reader never loses the line they were on.
class ReflowText extends StatefulWidget {
  /// Creates reflowing text.
  const ReflowText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.duration = const Duration(milliseconds: 520),
    this.stagger = 0.25,
    this.curve = MotionCurves.move,
  }) : assert(stagger >= 0 && stagger < 1);

  /// The text. Meant for paragraphs, not whole chapters.
  final String text;

  /// Text style. Changing it starts the movement.
  final TextStyle? style;

  /// Alignment of lines.
  final TextAlign textAlign;

  /// Length of the movement.
  final Duration duration;

  /// Share of [duration] by which the last word trails the first.
  final double stagger;

  /// Easing of each word.
  final Curve curve;

  @override
  State<ReflowText> createState() => _ReflowTextState();
}

class _Word {
  _Word(this.painter, this.at);
  final TextPainter painter;
  final Offset at;
}

class _ReflowTextState extends State<ReflowText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  List<_Word> _words = const [];
  List<Offset> _from = const [];
  List<double> _fromScale = const [];
  double _height = 0;
  double _fromHeight = 0;
  Object? _made;
  String? _madeText;
  bool _pending = false;

  double get _t => _pending ? 0 : _move.value;

  double _own(int i) {
    final n = _words.length;
    final start = n < 2 ? 0.0 : widget.stagger * i / (n - 1);
    return Interval(
      start,
      start + 1 - widget.stagger,
      curve: widget.curve,
    ).transform(_t);
  }

  void _layout(double width, TextStyle style, TextScaler scaler) {
    final key = (widget.text, style, scaler, width, widget.textAlign);
    if (key == _made) return;
    // Where every word is this instant, also in the middle of a move.
    final sameWords = _madeText == widget.text;
    final shown = [
      for (final (i, w) in _words.indexed)
        Offset.lerp(_from[i], w.at, _own(i))!,
    ];
    final sizes = [
      for (final (i, w) in _words.indexed)
        w.painter.height * lerpDouble(_fromScale[i], 1, _own(i))!,
    ];
    final shownHeight = lerpDouble(
      _fromHeight,
      _height,
      widget.curve.transform(_t),
    )!;
    final first = _made == null;
    _made = key;
    _madeText = widget.text;

    TextPainter make(String s) => TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      textAlign: widget.textAlign,
    );
    final whole = make(widget.text)..layout(maxWidth: width);
    for (final w in _words) {
      w.painter.dispose();
    }
    _words = [
      for (final m in RegExp(r'\S+').allMatches(widget.text))
        () {
          final p = make(m[0]!)..layout();
          final own = p.getOffsetForCaret(
            const TextPosition(offset: 0),
            Rect.zero,
          );
          final there = whole.getOffsetForCaret(
            TextPosition(offset: m.start),
            Rect.zero,
          );
          return _Word(p, there - own);
        }(),
    ];
    _height = whole.height;
    whole.dispose();

    if (first || !sameWords || Motion.reduced(context)) {
      _from = [for (final w in _words) w.at];
      _fromScale = List.filled(_words.length, 1);
      _fromHeight = _height;
      return;
    }
    _from = shown;
    _fromScale = [
      for (final (i, w) in _words.indexed)
        sizes[i] / math.max(0.01, w.painter.height),
    ];
    _fromHeight = shownHeight;
    // Layout is no moment to start a controller; the next frame is.
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!mounted) return;
      _move
        ..duration = widget.duration
        ..forward(from: 0);
    });
  }

  @override
  void dispose() {
    _move.dispose();
    for (final w in _words) {
      w.painter.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: widget.text,
      child: LayoutBuilder(
        builder: (context, box) {
          _layout(box.maxWidth, style, scaler);
          return AnimatedBuilder(
            animation: _move,
            builder: (context, _) => CustomPaint(
              size: Size(
                box.maxWidth,
                lerpDouble(_fromHeight, _height, widget.curve.transform(_t))!,
              ),
              painter: _ReflowPainter(
                _words,
                [
                  for (final (i, w) in _words.indexed)
                    Offset.lerp(_from[i], w.at, _own(i))!,
                ],
                [
                  for (var i = 0; i < _words.length; i++)
                    lerpDouble(_fromScale[i], 1, _own(i))!,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReflowPainter extends CustomPainter {
  _ReflowPainter(this.words, this.places, this.scales);
  final List<_Word> words;
  final List<Offset> places;
  final List<double> scales;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, w) in words.indexed) {
      if ((scales[i] - 1).abs() < 0.001) {
        w.painter.paint(canvas, places[i]);
        continue;
      }
      canvas
        ..save()
        ..translate(places[i].dx, places[i].dy)
        ..scale(scales[i]);
      w.painter.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ReflowPainter old) => true;
}
