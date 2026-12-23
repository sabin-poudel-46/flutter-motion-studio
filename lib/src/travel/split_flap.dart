import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A departure board row that flaps through the alphabet to its new text.
class SplitFlap extends StatefulWidget {
  /// Creates a split-flap row.
  const SplitFlap({
    super.key,
    required this.text,
    this.columns,
    this.cellWidth = 26,
    this.cellHeight = 40,
    this.gap = 3,
    this.color = const Color(0xFF1C2027),
    this.textColor = const Color(0xFFF7F2E4),
    this.textStyle,
    this.flipDuration = const Duration(milliseconds: 90),
    this.maxFlips = 9,
    this.stagger = const Duration(milliseconds: 45),
    this.onSettled,
  });

  /// What the board should say. Shown in capitals.
  final String text;

  /// Number of cells. Shorter text is padded, longer text is cut.
  final int? columns;

  /// Cell width. The row scales down if it does not fit.
  final double cellWidth;

  /// Cell height.
  final double cellHeight;

  /// Space between cells.
  final double gap;

  /// Flap colour.
  final Color color;

  /// Letter colour.
  final Color textColor;

  /// Letter style. Size and colour are set by the board.
  final TextStyle? textStyle;

  /// Time for one flap to fall.
  final Duration flipDuration;

  /// Most letters a cell will pass on its way.
  final int maxFlips;

  /// Delay between neighbouring cells.
  final Duration stagger;

  /// Called when the last flap has landed.
  final VoidCallback? onSettled;

  @override
  State<SplitFlap> createState() => _SplitFlapState();
}

class _SplitFlapState extends State<SplitFlap>
    with SingleTickerProviderStateMixin {
  static const _reel = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:-.'";

  late final AnimationController _time = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s.isCompleted) Motion.report(widget.onSettled);
    });
  late List<List<String>> _paths = [
    for (final c in _cells(widget)) [c],
  ];
  final Map<String, TextPainter> _glyphs = {};
  TextStyle? _style;

  static List<String> _cells(SplitFlap w) {
    final n = w.columns ?? w.text.length;
    final text = w.text.toUpperCase().padRight(n);
    return [for (var i = 0; i < n; i++) text[i]];
  }

  double get _micros => _time.value * (_time.duration?.inMicroseconds ?? 0);

  /// How many flaps cell [i] has dropped so far.
  double _progress(int i) {
    final path = _paths[i];
    if (path.length < 2) return 0;
    final t = _micros - widget.stagger.inMicroseconds * i;
    return (t / math.max(1, widget.flipDuration.inMicroseconds)).clamp(
      0.0,
      path.length - 1.0,
    );
  }

  @override
  void didUpdateWidget(SplitFlap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text && oldWidget.columns == widget.columns) {
      return;
    }
    final next = _cells(widget);
    final now = [
      for (var i = 0; i < next.length; i++)
        i < _paths.length ? _paths[i][_progress(i).round()] : ' ',
    ];
    _paths = [for (var i = 0; i < next.length; i++) _route(now[i], next[i])];
    var last = Duration.zero;
    for (final (i, path) in _paths.indexed) {
      if (path.length < 2) continue;
      final end = widget.stagger * i + widget.flipDuration * (path.length - 1);
      if (end > last) last = end;
    }
    _time.duration = last + const Duration(milliseconds: 1);
    Motion.play(context, _time);
  }

  /// Letters shown between [from] and [to]: always forward, like the reel, but
  /// joining it late when the way is long.
  List<String> _route(String from, String to) {
    if (from == to) return [to];
    final a = math.max(0, _reel.indexOf(from));
    final b = _reel.indexOf(to);
    if (b < 0) return [from, to];
    final distance = (b - a) % _reel.length;
    final steps = math.min(distance, math.max(1, widget.maxFlips));
    return [
      from,
      for (var i = steps - 1; i >= 0; i--) _reel[(b - i) % _reel.length],
    ];
  }

  TextPainter _glyph(String c) => _glyphs.putIfAbsent(
    c,
    () => TextPainter(
      text: TextSpan(text: c, style: _style),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  void _clear() {
    for (final g in _glyphs.values) {
      g.dispose();
    }
    _glyphs.clear();
  }

  @override
  void dispose() {
    _time.dispose();
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .merge(const TextStyle(fontWeight: FontWeight.w700))
        .merge(widget.textStyle)
        .copyWith(
          fontSize: widget.cellHeight * 0.66,
          height: 1,
          letterSpacing: 0,
          color: widget.textColor,
        );
    if (style != _style) {
      _style = style;
      _clear();
    }
    final n = _paths.length;
    return Semantics(
      label: widget.text,
      liveRegion: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(
              math.max(0, n * (widget.cellWidth + widget.gap) - widget.gap),
              widget.cellHeight,
            ),
            painter: _BoardPainter(this, _paths, widget),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.board, this.paths, this.config)
    : super(repaint: board._time);

  final _SplitFlapState board;
  final List<List<String>> paths;
  final SplitFlap config;

  @override
  void paint(Canvas canvas, Size size) {
    final w = config.cellWidth;
    final h = config.cellHeight;
    for (final (i, path) in paths.indexed) {
      final p = board._progress(i);
      final step = math.min(p.floor(), path.length - 1);
      final f = p - step;
      canvas
        ..save()
        ..translate(i * (w + config.gap), 0);
      final now = path[step];
      if (f <= 0) {
        _half(canvas, now, top: true);
        _half(canvas, now, top: false);
      } else {
        final next = path[step + 1];
        _half(canvas, next, top: true);
        _half(canvas, now, top: false);
        // The flap falls under gravity: face of the old letter, then the back
        // of it, which carries the lower half of the new one.
        final fall = f * f;
        final front = fall < 0.5;
        final squash = math.cos(fall * math.pi).abs();
        canvas
          ..save()
          ..translate(0, h / 2)
          ..scale(1, math.max(0.01, squash))
          ..translate(0, -h / 2);
        _half(
          canvas,
          front ? now : next,
          top: front,
          shade: front ? 0.35 * fall * 2 : 0.35 * (1 - fall) * 2,
        );
        canvas.restore();
      }
      canvas
        ..drawRect(
          Rect.fromLTWH(0, h / 2 - 0.75, w, 1.5),
          Paint()..color = Colors.black.withValues(alpha: 0.55),
        )
        ..restore();
    }
  }

  void _half(Canvas canvas, String c, {required bool top, double shade = 0}) {
    final w = config.cellWidth;
    final h = config.cellHeight;
    final r = Radius.circular(w * 0.16);
    final box = RRect.fromRectAndCorners(
      top ? Rect.fromLTWH(0, 0, w, h / 2) : Rect.fromLTWH(0, h / 2, w, h / 2),
      topLeft: top ? r : Radius.zero,
      topRight: top ? r : Radius.zero,
      bottomLeft: top ? Radius.zero : r,
      bottomRight: top ? Radius.zero : r,
    );
    canvas
      ..save()
      ..clipRRect(box)
      ..drawRRect(
        box,
        Paint()
          ..color = top
              ? Color.lerp(config.color, Colors.white, 0.07)!
              : config.color,
      );
    final glyph = board._glyph(c);
    final fit = math.min(1.0, w * 0.86 / math.max(1, glyph.width));
    canvas
      ..save()
      ..translate(w / 2, h / 2)
      ..scale(fit, 1);
    glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
    canvas.restore();
    if (shade > 0) {
      canvas.drawRRect(
        box,
        Paint()..color = Colors.black.withValues(alpha: shade.clamp(0, 1)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.paths != paths || old.config != config;
}
