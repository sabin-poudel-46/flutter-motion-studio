import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Product stage whose backdrop is flooded by the colour you pick.
class ColorwayPicker extends StatefulWidget {
  /// Creates a colour picker with a product stage.
  const ColorwayPicker({
    super.key,
    required this.colors,
    required this.index,
    required this.onChanged,
    required this.builder,
    this.labels = const [],
    this.height = 280,
    this.radius = 28,
    this.tint = 0.72,
    this.duration = const Duration(milliseconds: 760),
    this.curve = MotionCurves.move,
  });

  /// Available colours.
  final List<Color> colors;

  /// Selected colour.
  final int index;

  /// Called with the tapped colour.
  final ValueChanged<int> onChanged;

  /// Builds the product in the given colour.
  final Widget Function(BuildContext context, Color color) builder;

  /// Names of the colours for accessibility.
  final List<String> labels;

  /// Height including the swatches.
  final double height;

  /// Corner radius.
  final double radius;

  /// How much white is mixed into the backdrop, from 0 to 1.
  final double tint;

  /// Length of the flood.
  final Duration duration;

  /// Easing of the flood.
  final Curve curve;

  @override
  State<ColorwayPicker> createState() => _ColorwayPickerState();
}

class _ColorwayPickerState extends State<ColorwayPicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flood = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late Color _under = widget.colors[widget.index];

  @override
  void didUpdateWidget(ColorwayPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _flood.duration = widget.duration;
    if (oldWidget.index != widget.index) {
      _under = oldWidget.colors[oldWidget.index];
      Motion.play(context, _flood);
    }
  }

  @override
  void dispose() {
    _flood.dispose();
    super.dispose();
  }

  Color _wash(Color c) => Color.lerp(c, Colors.white, widget.tint)!;

  @override
  Widget build(BuildContext context) {
    assert(widget.colors.isNotEmpty);
    final color = widget.colors[widget.index];
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = math.min(52.0, box.maxWidth / widget.colors.length);
            final first =
                (box.maxWidth - slot * widget.colors.length) / 2 + slot / 2;
            final source = Offset(
              first + slot * widget.index,
              widget.height - 38,
            );
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FloodPainter(
                      _flood,
                      widget.curve,
                      _wash(_under),
                      _wash(color),
                      source,
                    ),
                  ),
                ),
                Positioned.fill(
                  bottom: 70,
                  child: AnimatedBuilder(
                    animation: _flood,
                    builder: (context, _) {
                      final t = _flood.value;
                      // The product turns over just as the wave reaches it.
                      final hop = math.sin(
                        const Interval(0.12, 0.62).transform(t) * math.pi,
                      );
                      final shown = t < 0.36 ? _under : color;
                      return Transform.translate(
                        offset: Offset(0, -10 * hop),
                        child: Transform.scale(
                          scaleX: 1 - 0.14 * hop,
                          scaleY: 1 + 0.05 * hop,
                          child: Center(child: widget.builder(context, shown)),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  height: 52,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (i, c) in widget.colors.indexed)
                        _Swatch(
                          color: c,
                          width: slot,
                          selected: i == widget.index,
                          label: i < widget.labels.length
                              ? widget.labels[i]
                              : 'Colour ${i + 1}',
                          onTap: () => widget.onChanged(i),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.width,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final double width;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 52,
        child: SpringBuilder(
          value: selected ? 1 : 0,
          spring: MotionSprings.bouncy,
          builder: (context, t, _) => Center(
            child: Container(
              width: 30 + 6 * t,
              height: 30 + 6 * t,
              padding: EdgeInsets.all(math.max(0, 5 * t)),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: t.clamp(0, 1)),
                  width: 2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FloodPainter extends CustomPainter {
  _FloodPainter(this.time, this.curve, this.under, this.over, this.source)
    : super(repaint: time);

  final Animation<double> time;
  final Curve curve;
  final Color under;
  final Color over;
  final Offset source;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final t = curve.transform(time.value);
    if (t >= 1) {
      canvas.drawRect(bounds, Paint()..color = over);
      return;
    }
    final reach =
        Offset(
          math.max(source.dx, size.width - source.dx),
          math.max(source.dy, size.height - source.dy),
        ).distance *
        1.12;
    canvas.drawRect(bounds, Paint()..color = under);
    // A wavering edge reads as liquid rather than as a mask.
    final path = Path();
    final wobble = 0.045 * math.sin(t * math.pi);
    for (var i = 0; i <= 72; i++) {
      final a = i / 72 * math.pi * 2;
      final r = reach * t * (1 + wobble * math.sin(a * 5 + t * 7));
      final p = source + Offset.fromDirection(a, r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = over);
  }

  @override
  bool shouldRepaint(_FloodPainter old) =>
      old.under != under || old.over != over || old.source != source;
}
