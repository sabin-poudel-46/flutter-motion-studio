import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Text that is covered word by word until it is unlocked. The covers then
/// draw back in reading order.
class UnlockText extends StatelessWidget {
  /// Creates covered text.
  const UnlockText({
    super.key,
    required this.text,
    required this.unlocked,
    this.free = 0,
    this.gate,
    this.style,
    this.coverColor,
    this.duration = const Duration(milliseconds: 1500),
    this.curve = MotionCurves.move,
    this.lockedLabel = 'The rest is locked',
  });

  /// The whole text. Anything secret should not reach the app before it has
  /// been paid for; pass filler of similar length until then.
  final String text;

  /// Whether everything may be read. Set it when access is confirmed.
  final bool unlocked;

  /// Number of characters that can always be read.
  final int free;

  /// Shown over the covered part, for example an offer.
  final Widget? gate;

  /// Text style.
  final TextStyle? style;

  /// Colour of the covers.
  final Color? coverColor;

  /// Time to uncover everything.
  final Duration duration;

  /// Easing of each word.
  final Curve curve;

  /// Read out in place of the covered text.
  final String lockedLabel;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final ink = style.color ?? Theme.of(context).colorScheme.onSurface;
    final open = math.min(free, text.length);
    final gate = this.gate;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Semantics(
          label: unlocked ? text : '${text.substring(0, open)} … $lockedLabel',
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: unlocked ? 1 : 0),
            duration: Motion.duration(
              context,
              unlocked ? duration : duration * 0.4,
            ),
            builder: (context, t, _) => LayoutBuilder(
              builder: (context, box) => _Covered(
                text: text,
                style: style,
                scaler: MediaQuery.textScalerOf(context),
                direction: Directionality.of(context),
                width: box.maxWidth,
                free: open,
                t: t,
                curve: curve,
                cover: coverColor ?? ink.withValues(alpha: ink.a * 0.16),
              ),
            ),
          ),
        ),
        if (gate != null)
          SpringBuilder(
            value: unlocked ? 1 : 0,
            spring: MotionSprings.smooth,
            builder: (context, t, child) => t > 0.98
                ? const SizedBox()
                : Opacity(
                    opacity: (1 - t * 1.4).clamp(0, 1),
                    child: Transform.translate(
                      offset: Offset(0, 46 * t),
                      child: child,
                    ),
                  ),
            child: IgnorePointer(
              ignoring: unlocked,
              child: ExcludeSemantics(excluding: unlocked, child: gate),
            ),
          ),
      ],
    );
  }
}

class _Covered extends StatefulWidget {
  const _Covered({
    required this.text,
    required this.style,
    required this.scaler,
    required this.direction,
    required this.width,
    required this.free,
    required this.t,
    required this.curve,
    required this.cover,
  });

  final String text;
  final TextStyle style;
  final Curve curve;
  final TextScaler scaler;
  final TextDirection direction;
  final double width;
  final int free;
  final double t;
  final Color cover;

  @override
  State<_Covered> createState() => _CoveredState();
}

class _CoveredState extends State<_Covered> {
  TextPainter? _painter;
  List<Rect> _words = const [];

  @override
  void initState() {
    super.initState();
    _layout();
  }

  @override
  void didUpdateWidget(_Covered old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text ||
        old.style != widget.style ||
        old.scaler != widget.scaler ||
        old.direction != widget.direction ||
        old.width != widget.width ||
        old.free != widget.free) {
      _layout();
    }
  }

  void _layout() {
    _painter?.dispose();
    final painter = _painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textScaler: widget.scaler,
      textDirection: widget.direction,
    )..layout(maxWidth: widget.width);
    _words = [
      for (final m in RegExp(r'\S+').allMatches(widget.text))
        if (m.end > widget.free)
          for (final b in painter.getBoxesForSelection(
            TextSelection(
              baseOffset: math.max(m.start, widget.free),
              extentOffset: m.end,
            ),
          ))
            b.toRect(),
    ];
  }

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: _painter!.size,
    painter: _CoverPainter(
      _painter!,
      _words,
      widget.t,
      widget.curve,
      widget.cover,
    ),
  );
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.text, this.words, this.t, this.curve, this.color);
  final TextPainter text;
  final List<Rect> words;
  final double t;
  final Curve curve;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1 || words.isEmpty) {
      text.paint(canvas, Offset.zero);
      return;
    }
    final hidden = Path();
    final covers = Paint()..color = color;
    const each = 0.28;
    for (final (i, r) in words.indexed) {
      final from = (1 - each) * i / words.length;
      final own = curve.transform(((t - from) / each).clamp(0.0, 1.0));
      if (own >= 1) continue;
      final left = r.left + r.width * own;
      hidden.addRect(
        Rect.fromLTRB(
          left - (own == 0 ? 2 : 0),
          r.top - 1,
          r.right + 2,
          r.bottom + 1,
        ),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            left,
            r.top + r.height * 0.24,
            r.right,
            r.bottom - r.height * 0.18,
          ),
          Radius.circular(r.height * 0.14),
        ),
        covers,
      );
    }
    // Letters are cut away under the covers, not merely painted over.
    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect((Offset.zero & size).inflate(4)),
          hidden,
        ),
      );
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.t != t || old.color != color || old.words != words;
}
