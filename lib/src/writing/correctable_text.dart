import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../core/motion.dart';

/// Something to look at again in a [CorrectableText].
@immutable
class TextIssue {
  /// Marks the characters from [start] up to [end].
  const TextIssue(this.start, this.end, {this.color});

  /// First character.
  final int start;

  /// Character after the last one.
  final int end;

  /// Colour of the wavy line. Defaults to the error colour.
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is TextIssue &&
      other.start == start &&
      other.end == end &&
      other.color == color;

  @override
  int get hashCode => Object.hash(start, end, color);
}

/// Text that corrects itself in place. Change it and only the words that differ
/// are swapped, while the rest of the line makes room.
class CorrectableText extends StatefulWidget {
  /// Creates correctable text.
  const CorrectableText({
    super.key,
    required this.text,
    this.issues = const [],
    this.selected,
    this.onIssueTap,
    this.style,
    this.correctedColor = const Color(0xFF23845B),
    this.duration = const Duration(milliseconds: 620),
  });

  /// The text. Meant for paragraphs, not whole chapters.
  final String text;

  /// Passages underlined with a wavy line.
  final List<TextIssue> issues;

  /// The issue being looked at, which is tinted.
  final TextIssue? selected;

  /// Called with a tapped issue.
  final ValueChanged<TextIssue>? onIssueTap;

  /// Text style.
  final TextStyle? style;

  /// Colour that lingers for a moment on words that were changed.
  final Color correctedColor;

  /// Length of a correction.
  final Duration duration;

  @override
  State<CorrectableText> createState() => _CorrectableTextState();
}

class _Token {
  _Token(this.text, this.start);
  final String text;
  final int start;
  late TextPainter painter;
  Offset at = Offset.zero;
}

class _CorrectableTextState extends State<CorrectableText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _go = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  List<_Token> _now = [];
  List<_Token> _old = [];
  // For every current word, the word it was before; null if it is new.
  List<Offset?> _from = [];
  List<_Token> _dropped = [];
  double _height = 0;
  double _oldHeight = 0;
  TextPainter? _whole;
  Object? _made;
  bool _changed = false;

  @override
  void didUpdateWidget(CorrectableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _go.duration = widget.duration;
    if (oldWidget.text != widget.text) {
      _changed = true;
      Motion.play(context, _go);
    }
  }

  void _layout(double width, TextStyle style, TextScaler scaler) {
    final key = (widget.text, style, scaler, width);
    if (key == _made) return;
    _made = key;
    TextPainter make(String s) => TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    );
    _whole?.dispose();
    final whole = _whole = make(widget.text)..layout(maxWidth: width);
    for (final t in _dropped) {
      t.painter.dispose();
    }
    _dropped = [];
    _old = _now;
    _oldHeight = _height;
    _now = [
      for (final m in RegExp(r'\S+').allMatches(widget.text))
        _Token(m[0]!, m.start)
          ..painter = (make(m[0]!)..layout())
          ..at = whole.getOffsetForCaret(
            TextPosition(offset: m.start),
            Rect.zero,
          ),
    ];
    _height = whole.height;
    if (!_changed) {
      // A new width or size, not a correction.
      _from = [for (final t in _now) t.at];
      _oldHeight = _height;
      for (final t in _old) {
        t.painter.dispose();
      }
      _old = [];
      return;
    }
    _changed = false;
    // What the two versions share at either end stays; the middle is swapped.
    final most = math.min(_old.length, _now.length);
    var head = 0;
    while (head < most && _old[head].text == _now[head].text) {
      head++;
    }
    var tail = 0;
    while (tail < most - head &&
        _old[_old.length - 1 - tail].text ==
            _now[_now.length - 1 - tail].text) {
      tail++;
    }
    _from = [
      for (var i = 0; i < _now.length; i++)
        if (i < head)
          _old[i].at
        else if (i >= _now.length - tail)
          _old[_old.length - (_now.length - i)].at
        else
          null,
    ];
    _dropped = _old.sublist(head, _old.length - tail);
    for (final (i, t) in _old.indexed) {
      if (i < head || i >= _old.length - tail) t.painter.dispose();
    }
    _old = [];
  }

  void _tap(Offset p) {
    for (final issue in widget.issues) {
      if (_boxes(_whole!, issue).any((r) => r.inflate(8).contains(p))) {
        widget.onIssueTap?.call(issue);
        return;
      }
    }
  }

  static List<Rect> _boxes(TextPainter text, TextIssue issue) {
    final n = text.plainText.length;
    return [
      for (final b in text.getBoxesForSelection(
        TextSelection(
          baseOffset: issue.start.clamp(0, n),
          extentOffset: issue.end.clamp(0, n),
        ),
      ))
        b.toRect(),
    ];
  }

  @override
  void dispose() {
    _go.dispose();
    _whole?.dispose();
    for (final t in [..._now, ..._dropped]) {
      t.painter.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    final n = widget.text.length;
    return Semantics(
      label: widget.text,
      customSemanticsActions: {
        if (widget.onIssueTap != null)
          for (final issue in widget.issues)
            CustomSemanticsAction(
              label:
                  'Review “${widget.text.substring(issue.start.clamp(0, n), issue.end.clamp(0, n))}”',
            ): () =>
                widget.onIssueTap!(issue),
      },
      child: LayoutBuilder(
        builder: (context, box) {
          _layout(box.maxWidth, style, scaler);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: widget.onIssueTap == null
                ? null
                : (d) => _tap(d.localPosition),
            child: AnimatedBuilder(
              animation: _go,
              builder: (context, _) => CustomPaint(
                size: Size(
                  box.maxWidth,
                  _oldHeight +
                      (_height - _oldHeight) *
                          MotionCurves.move.transform(_go.value),
                ),
                painter: _CorrectionPainter(
                  this,
                  widget,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CorrectionPainter extends CustomPainter {
  _CorrectionPainter(this.state, this.config, this.error);
  final _CorrectableTextState state;
  final CorrectableText config;
  final Color error;

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._go.value;
    double part(double a, double b, Curve c) =>
        c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    final move = part(0, 0.62, MotionCurves.move);
    final leave = part(0, 0.42, Curves.easeInCubic);
    final arrive = part(0.22, 0.8, MotionCurves.enter);
    // Lines first, letters above them.
    for (final issue in config.issues) {
      final color = issue.color ?? error;
      final chosen = issue == config.selected;
      for (final r in _CorrectableTextState._boxes(state._whole!, issue)) {
        if (chosen) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(r.left - 3, r.top + 1, r.right + 3, r.bottom + 1),
              const Radius.circular(5),
            ),
            Paint()..color = color.withValues(alpha: 0.14),
          );
        }
        _wave(canvas, r, color.withValues(alpha: color.a * arrive));
      }
    }
    for (final (i, token) in state._now.indexed) {
      final from = state._from[i];
      if (from != null) {
        token.painter.paint(canvas, Offset.lerp(from, token.at, move)!);
        continue;
      }
      final h = token.painter.height;
      final box = token.at & token.painter.size;
      // The new word rises into the line and a stroke under it fades.
      final glow = 1 - part(0.66, 1, Curves.easeIn);
      canvas.drawLine(
        box.bottomLeft - Offset(0, h * 0.06),
        Offset(box.left + box.width * arrive, box.bottom - h * 0.06),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = config.correctedColor.withValues(alpha: arrive * glow),
      );
      _faded(canvas, token, arrive, Offset(0, (1 - arrive) * h * 0.55));
    }
    if (leave < 1) {
      for (final token in state._dropped) {
        _faded(
          canvas,
          token,
          1 - leave,
          Offset(0, leave * token.painter.height * 0.5),
        );
      }
    }
  }

  void _faded(Canvas canvas, _Token token, double alpha, Offset by) {
    if (alpha <= 0) return;
    if (alpha >= 1) {
      token.painter.paint(canvas, token.at + by);
      return;
    }
    // A layer the size of one word, for a few frames.
    canvas.saveLayer(
      (token.at + by) & token.painter.size,
      Paint()..color = Colors.black.withValues(alpha: alpha),
    );
    token.painter.paint(canvas, token.at + by);
    canvas.restore();
  }

  void _wave(Canvas canvas, Rect r, Color color) {
    final y = r.bottom - r.height * 0.05;
    final path = Path()..moveTo(r.left, y);
    const step = 3.6;
    var up = true;
    for (var x = r.left; x < r.right - 0.5; x += step) {
      final to = math.min(x + step, r.right);
      path.quadraticBezierTo((x + to) / 2, y + (up ? -2.6 : 2.6), to, y);
      up = !up;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_CorrectionPainter old) => true;
}
