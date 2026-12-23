import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A stroke of highlighter over part of a [HighlightText].
@immutable
class TextMark {
  /// Marks the characters from [start] up to [end].
  const TextMark(this.start, this.end, this.color);

  /// First marked character.
  final int start;

  /// Character after the last marked one.
  final int end;

  /// Ink colour. It is drawn translucent, behind the letters.
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is TextMark &&
      other.start == start &&
      other.end == end &&
      other.color == color;

  @override
  int get hashCode => Object.hash(start, end, color);
}

/// Text you mark by holding and dragging. The ink sweeps along each line, and
/// is wiped off the way it came.
class HighlightText extends StatefulWidget {
  /// Creates markable text.
  const HighlightText({
    super.key,
    required this.text,
    required this.marks,
    this.onMark,
    this.onMarkTap,
    this.style,
    this.penColor = const Color(0xFFFFD84D),
    this.opacity = 0.55,
    this.speed = 900,
  }) : assert(speed > 0);

  /// The text.
  final String text;

  /// Current marks.
  final List<TextMark> marks;

  /// Called with a new mark, widened to whole words, when a drag ends. Without
  /// it the text cannot be marked by hand.
  final ValueChanged<TextMark>? onMark;

  /// Called when a mark is tapped.
  final ValueChanged<TextMark>? onMarkTap;

  /// Text style.
  final TextStyle? style;

  /// Colour used for marks made by hand.
  final Color penColor;

  /// Strength of the ink.
  final double opacity;

  /// How fast the pen moves, in logical pixels per second.
  final double speed;

  @override
  State<HighlightText> createState() => _HighlightTextState();
}

class _HighlightTextState extends State<HighlightText>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  // Length of ink on the page for each mark, including those being wiped.
  late final Map<TextMark, double> _ink = {
    for (final m in widget.marks) m: double.infinity,
  };
  TextPainter? _text;
  int? _anchor;
  TextMark? _draft;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(HighlightText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _ink.clear();
    final still = Motion.reduced(context);
    for (final m in widget.marks) {
      _ink.putIfAbsent(m, () => still ? double.infinity : 0);
    }
    if (still) _ink.removeWhere((m, _) => !widget.marks.contains(m));
    if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    var busy = false;
    for (final m in [..._ink.keys]) {
      final whole = _length(m);
      final had = math.min(_ink[m]!, whole);
      if (widget.marks.contains(m)) {
        if (_ink[m]! >= whole) continue;
        _ink[m] = had + dt * widget.speed;
        busy = true;
      } else {
        // Wiping is quicker than writing.
        final left = had - dt * widget.speed * 1.8;
        if (left <= 0) {
          _ink.remove(m);
        } else {
          _ink[m] = left;
          busy = true;
        }
      }
    }
    _frame.value++;
    if (!busy) _ticker.stop();
  }

  List<Rect> _lines(TextMark m) {
    final painter = _text;
    if (painter == null) return const [];
    final out = <Rect>[];
    for (final b in painter.getBoxesForSelection(
      TextSelection(
        baseOffset: m.start.clamp(0, widget.text.length),
        extentOffset: m.end.clamp(0, widget.text.length),
      ),
    )) {
      final r = b.toRect();
      if (r.width < 0.5) continue;
      if (out.isNotEmpty && (out.last.center.dy - r.center.dy).abs() < 2) {
        out.last = out.last.expandToInclude(r);
      } else {
        out.add(r);
      }
    }
    return out;
  }

  double _length(TextMark m) => _lines(m).fold(0, (sum, r) => sum + r.width);

  TextRange _word(Offset p) {
    final painter = _text!;
    return painter.getWordBoundary(painter.getPositionForOffset(p));
  }

  void _press(Offset p) {
    final word = _word(p);
    _anchor = word.start;
    _stretch(p);
  }

  void _stretch(Offset p) {
    final anchor = _anchor;
    if (anchor == null) return;
    final word = _word(p);
    final first = _text!.getWordBoundary(TextPosition(offset: anchor));
    var start = math.min(first.start, word.start);
    var end = math.max(first.end, word.end);
    while (end > start && widget.text[end - 1].trim().isEmpty) {
      end--;
    }
    while (start < end && widget.text[start].trim().isEmpty) {
      start++;
    }
    final next = TextMark(start, end, widget.penColor);
    if (next != _draft) setState(() => _draft = next);
  }

  void _lift() {
    final mark = _draft;
    _anchor = null;
    if (mark == null) return;
    setState(() => _draft = null);
    if (mark.end <= mark.start) return;
    // It is on the page already, so it is not drawn a second time.
    _ink[mark] = double.infinity;
    widget.onMark?.call(mark);
    if (!widget.marks.contains(mark)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.marks.contains(mark)) {
          setState(() => _ink.remove(mark));
        }
      });
    }
  }

  void _tap(Offset p) {
    for (final m in widget.marks.reversed) {
      if (_lines(m).any((r) => r.inflate(3).contains(p))) {
        widget.onMarkTap?.call(m);
        return;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _text?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final marked = [
      for (final m in widget.marks)
        widget.text.substring(
          m.start.clamp(0, widget.text.length),
          m.end.clamp(0, widget.text.length),
        ),
    ];
    return Semantics(
      label: widget.text,
      value: marked.isEmpty ? null : 'Highlighted: ${marked.join('; ')}',
      child: LayoutBuilder(
        builder: (context, box) {
          _text?.dispose();
          final painter = _text = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: box.maxWidth);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: widget.onMarkTap == null
                ? null
                : (d) => _tap(d.localPosition),
            onLongPressStart: widget.onMark == null
                ? null
                : (d) => _press(d.localPosition),
            onLongPressMoveUpdate: (d) => _stretch(d.localPosition),
            onLongPressEnd: (_) => _lift(),
            onLongPressCancel: _lift,
            child: CustomPaint(
              size: Size(painter.width, painter.height),
              painter: _MarkPainter(this, painter, _draft, widget.opacity),
            ),
          );
        },
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.state, this.text, this.draft, this.opacity)
    : super(repaint: state._frame);
  final _HighlightTextState state;
  final TextPainter text;
  final TextMark? draft;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    for (final MapEntry(key: mark, value: ink) in state._ink.entries) {
      _stroke(canvas, mark, ink);
    }
    if (draft != null) _stroke(canvas, draft!, double.infinity);
    text.paint(canvas, Offset.zero);
  }

  void _stroke(Canvas canvas, TextMark mark, double ink) {
    var left = ink;
    final paint = Paint()..color = mark.color.withValues(alpha: opacity);
    for (final (i, line) in state._lines(mark).indexed) {
      if (left <= 0) return;
      final wide = math.min(line.width, left);
      left -= line.width;
      // Covers the letters rather than the leading, with a chisel tip.
      final inset = line.height * 0.12;
      final r = Rect.fromLTRB(
        line.left - 2.5,
        line.top + inset,
        line.left + wide + 2.5,
        line.bottom - inset * 0.55,
      );
      final lean = r.height * 0.13;
      final wave = i.isEven ? 0.8 : -0.8;
      canvas.drawPath(
        Path()
          ..moveTo(r.left + lean, r.top + wave)
          ..quadraticBezierTo(r.center.dx, r.top - wave, r.right + lean, r.top)
          ..lineTo(r.right - lean, r.bottom + wave * 0.5)
          ..quadraticBezierTo(
            r.center.dx,
            r.bottom + wave,
            r.left - lean,
            r.bottom,
          )
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => true;
}
