import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/motion.dart';

/// A headline that is cut into strips and re-laid as the next one.
///
/// Change [text] and the strips shoot out to alternate sides while strips of
/// the new words come in behind them and line up.
class SlicedText extends StatefulWidget {
  /// Creates a headline.
  const SlicedText(
    this.text, {
    super.key,
    this.style = const TextStyle(fontSize: 64, fontWeight: FontWeight.w900),
    this.slices = 7,
    this.lean = 0.35,
    this.stagger = 0.35,
    this.duration = const Duration(milliseconds: 900),
    this.textAlign = TextAlign.center,
    this.onSettled,
  }) : assert(slices > 0, 'there must be something to cut');

  /// The words. Scaled down if they do not fit the width.
  final String text;

  /// Text style.
  final TextStyle style;

  /// Number of strips.
  final int slices;

  /// How far strips lean into their movement, as a slope.
  final double lean;

  /// Share of the time between the first strip and the last.
  final double stagger;

  /// Length of the change.
  final Duration duration;

  /// Horizontal alignment.
  final TextAlign textAlign;

  /// Called when the new words are in place.
  final VoidCallback? onSettled;

  @override
  State<SlicedText> createState() => _SlicedTextState();
}

class _SlicedTextState extends State<SlicedText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cut;
  late String _old = widget.text;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _cut = AnimationController(vsync: this, duration: widget.duration, value: 1)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          Motion.report(widget.onSettled);
        }
      });
  }

  @override
  void didUpdateWidget(SlicedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cut.duration = widget.duration;
    if (oldWidget.text == widget.text) return;
    // Before half way the new words are hardly there: keep the older ones.
    if (_cut.value > 0.5) _old = oldWidget.text;
    _turn++;
    Motion.play(context, _cut);
  }

  @override
  void dispose() {
    _cut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    final height = scaler.scale(style.fontSize ?? 14) * (style.height ?? 1.12);
    return Semantics(
      label: widget.text,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _SlicePainter(
              _cut,
              widget,
              _old,
              style,
              scaler,
              _turn.isEven,
            ),
          ),
        ),
      ),
    );
  }
}

class _SlicePainter extends CustomPainter {
  _SlicePainter(
    this.cut,
    this.config,
    this.old,
    this.style,
    this.scaler,
    this.swap,
  ) : super(repaint: cut);

  final Animation<double> cut;
  final SlicedText config;
  final String old;
  final TextStyle style;
  final TextScaler scaler;
  final bool swap;

  void _write(Canvas canvas, Size size, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final k = math.min(1.0, size.width / painter.width);
    final free = size.width - painter.width * k;
    final x = switch (config.textAlign) {
      TextAlign.left || TextAlign.start || TextAlign.justify => 0.0,
      TextAlign.right || TextAlign.end => free,
      TextAlign.center => free / 2,
    };
    canvas
      ..save()
      ..translate(x, (size.height - painter.height * k) / 2)
      ..scale(k);
    painter
      ..paint(canvas, Offset.zero)
      ..dispose();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = cut.value;
    if (t >= 1) {
      _write(canvas, size, config.text);
      return;
    }
    final n = config.slices;
    final tall = size.height / n;
    // Strips may run past the box, but only as far as the box is wide.
    canvas.clipRect(
      Rect.fromLTRB(
        -size.width * 0.12,
        -size.height,
        size.width * 1.12,
        size.height * 2,
      ),
    );
    for (var i = 0; i < n; i++) {
      final start = n < 2 ? 0.0 : config.stagger * i / (n - 1);
      final u = ((t - start) / (1 - config.stagger)).clamp(0.0, 1.0);
      final way = (i.isEven == swap) ? 1.0 : -1.0;
      final out = const Cubic(
        0.7,
        0,
        0.84,
        0,
      ).transform((u / 0.46).clamp(0.0, 1.0));
      final back = const Cubic(
        0.12,
        0.9,
        0.2,
        1,
      ).transform(((u - 0.38) / 0.62).clamp(0.0, 1.0));
      for (final (text, move, visible) in [
        (old, out * way, out < 1),
        (config.text, (back - 1) * way, back > 0),
      ]) {
        if (!visible) continue;
        final dx = move * size.width * 1.15;
        // Leans most where it is fastest and stands upright when it stops.
        final slope = config.lean * way * math.sin(move.abs() * math.pi);
        canvas
          ..save()
          ..translate(dx, 0)
          // Half a pixel of overlap hides the cuts.
          ..clipPath(
            Path()..addPolygon([
              Offset(-size.width + slope * tall, i * tall - 0.4),
              Offset(size.width * 2 + slope * tall, i * tall - 0.4),
              Offset(size.width * 2, (i + 1) * tall + 0.4),
              Offset(-size.width, (i + 1) * tall + 0.4),
            ], true),
          )
          ..transform(
            (Matrix4.identity()
                  ..translateByDouble(0, (i + 0.5) * tall, 0, 1)
                  ..setEntry(0, 1, -slope)
                  ..translateByDouble(0, -(i + 0.5) * tall, 0, 1))
                .storage,
          );
        _write(canvas, size, text);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_SlicePainter old) => true;
}
