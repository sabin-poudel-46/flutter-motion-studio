import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Slider that inflates a value balloon which leans against the drag.
class BalloonSlider extends StatefulWidget {
  /// Creates a slider.
  const BalloonSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.labelBuilder,
    this.color,
    this.trackHeight = 10,
    this.thumbSize = 28,
    this.balloonSize = 48,
    this.semanticLabel = 'Slider',
  }) : assert(max > min);

  /// Current value.
  final double value;

  /// Called while dragging.
  final ValueChanged<double> onChanged;

  /// Lowest value.
  final double min;

  /// Highest value.
  final double max;

  /// Text in the balloon. Defaults to the rounded value.
  final String Function(double value)? labelBuilder;

  /// Fill and balloon colour. Defaults to primary.
  final Color? color;

  /// Track thickness.
  final double trackHeight;

  /// Thumb diameter.
  final double thumbSize;

  /// Balloon diameter.
  final double balloonSize;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<BalloonSlider> createState() => _BalloonSliderState();
}

class _BalloonSliderState extends State<BalloonSlider> {
  bool _active = false;

  // The balloon hangs from a slow spring; the gap between it and the thumb is
  // what tilts it.
  static final _string = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 520),
    bounce: 0.45,
  );

  double get _fraction =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0, 1);

  String _label(double v) =>
      widget.labelBuilder?.call(v) ?? v.round().toString();

  void _nudge(double steps) {
    final step = (widget.max - widget.min) / 20;
    widget.onChanged(
      (widget.value + step * steps).clamp(widget.min, widget.max),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    final onColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : const Color(0xFF14171F);
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: _label(widget.value),
      increasedValue: _label(widget.value + (widget.max - widget.min) / 20),
      decreasedValue: _label(widget.value - (widget.max - widget.min) / 20),
      onIncrease: () => _nudge(1),
      onDecrease: () => _nudge(-1),
      excludeSemantics: true,
      child: SizedBox(
        height: 48,
        child: LayoutBuilder(
          builder: (context, box) {
            final travel = box.maxWidth - widget.thumbSize;
            void seek(double dx) {
              final f = ((dx - widget.thumbSize / 2) / travel).clamp(0.0, 1.0);
              widget.onChanged(widget.min + (widget.max - widget.min) * f);
            }

            final x = widget.thumbSize / 2 + travel * _fraction;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                setState(() => _active = true);
                seek(d.localPosition.dx);
              },
              onTapUp: (_) => setState(() => _active = false),
              onHorizontalDragStart: (_) => setState(() => _active = true),
              onHorizontalDragUpdate: (d) => seek(d.localPosition.dx),
              onHorizontalDragEnd: (_) => setState(() => _active = false),
              onHorizontalDragCancel: () => setState(() => _active = false),
              child: SpringBuilder(
                value: _active ? 1 : 0,
                spring: MotionSprings.bouncy,
                builder: (context, active, _) => SpringBuilder(
                  value: x,
                  spring: _string,
                  builder: (context, lagged, _) => _paint(
                    scheme,
                    color,
                    onColor,
                    x,
                    lagged,
                    active,
                    box.maxWidth,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _paint(
    ColorScheme scheme,
    Color color,
    Color onColor,
    double x,
    double lagged,
    double active,
    double width,
  ) {
    final a = active.clamp(0.0, 1.4);
    final track = widget.trackHeight * (1 + 0.25 * a);
    final thumb = widget.thumbSize * (1 - 0.18 * a);
    final lean = ((lagged - x) / 90).clamp(-0.75, 0.75);
    const mid = 24.0;
    final balloon = widget.balloonSize;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: mid - track / 2,
          height: track,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(track),
            ),
          ),
        ),
        Positioned(
          left: 0,
          width: x,
          top: mid - track / 2,
          height: track,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(track),
            ),
          ),
        ),
        Positioned(
          left: x - thumb / 2,
          top: mid - thumb / 2,
          child: Container(
            width: thumb,
            height: thumb,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: color, width: 4 + 3 * a.clamp(0, 1)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: x - balloon / 2,
          top: mid - widget.thumbSize / 2 - balloon * 1.22 - 4,
          child: Transform.rotate(
            angle: lean,
            alignment: const Alignment(0, 1.2),
            child: Transform.scale(
              scale: a,
              alignment: const Alignment(0, 1.2),
              child: CustomPaint(
                painter: _BalloonPainter(color),
                child: SizedBox(
                  width: balloon,
                  height: balloon * 1.22,
                  child: Align(
                    alignment: const Alignment(0, -0.32),
                    child: Text(
                      _label(widget.value),
                      style: TextStyle(
                        fontSize: balloon * 0.33,
                        fontWeight: FontWeight.w700,
                        color: onColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BalloonPainter extends CustomPainter {
  _BalloonPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w / 2, h)
        ..cubicTo(w * 0.36, h * 0.86, 0, h * 0.74, 0, w / 2)
        ..arcToPoint(Offset(w, w / 2), radius: Radius.circular(w / 2))
        ..cubicTo(w, h * 0.74, w * 0.64, h * 0.86, w / 2, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BalloonPainter old) => old.color != color;
}
