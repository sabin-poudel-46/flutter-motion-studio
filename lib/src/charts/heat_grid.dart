import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Activity by day, filling in as a diagonal wave.
///
/// Drag across it to inspect a day: the cell under the finger grows and
/// [onInspect] reports it. Shade alone never has to carry a number.
class HeatGrid extends StatefulWidget {
  /// Creates a heat grid, filled column by column.
  const HeatGrid({
    super.key,
    required this.values,
    this.rows = 7,
    this.gap = 4,
    this.radius = 5,
    this.lowColor = const Color(0xFF84B9F3),
    this.highColor = const Color(0xFF0E3D7E),
    this.emptyColor,
    this.onInspect,
    this.duration = const Duration(milliseconds: 1100),
    this.curve = Curves.easeOutBack,
    this.semanticLabel = 'Activity',
  }) : assert(rows > 0);

  /// Intensity of each cell from 0 to 1, column by column.
  final List<double> values;

  /// Cells per column.
  final int rows;

  /// Space between cells.
  final double gap;

  /// Corner radius of a cell.
  final double radius;

  /// Colour of the smallest amount above zero.
  final Color lowColor;

  /// Colour of the largest amount.
  final Color highColor;

  /// Colour of a day with nothing. Defaults to a faint text tone.
  final Color? emptyColor;

  /// Called with the inspected cell, and null when the finger lifts.
  final ValueChanged<int?>? onInspect;

  /// Length of the entrance.
  final Duration duration;

  /// Easing of each cell.
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<HeatGrid> createState() => _HeatGridState();
}

class _HeatGridState extends State<HeatGrid> with MotionTickers {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  bool _started = false;
  int? _hover;
  int _last = 0;

  int get _columns => (widget.values.length / widget.rows).ceil();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.play(context, _enter);
  }

  void _inspect(Offset p, double pitch) {
    final col = (p.dx / pitch).floor().clamp(0, _columns - 1);
    final row = (p.dy / pitch).floor().clamp(0, widget.rows - 1);
    final i = col * widget.rows + row;
    if (i >= widget.values.length || i == _hover) return;
    setState(() => _last = _hover = i);
    widget.onInspect?.call(i);
  }

  void _release() {
    if (_hover == null) return;
    setState(() => _hover = null);
    widget.onInspect?.call(null);
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = widget.values.where((v) => v > 0).length;
    return Semantics(
      label: widget.semanticLabel,
      value: '$active of ${widget.values.length} days active',
      child: LayoutBuilder(
        builder: (context, box) {
          if (widget.values.isEmpty) return const SizedBox();
          final pitch = (box.maxWidth + widget.gap) / _columns;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onPanDown: (d) => _inspect(d.localPosition, pitch),
            onPanUpdate: (d) => _inspect(d.localPosition, pitch),
            onPanEnd: (_) => _release(),
            onPanCancel: _release,
            child: ValuesBuilder(
              values: widget.values,
              duration: const Duration(milliseconds: 600),
              builder: (context, shown) => SpringBuilder(
                value: _hover == null ? 0 : 1,
                spring: MotionSprings.snappy,
                builder: (context, grow, _) => RepaintBoundary(
                  child: CustomPaint(
                    size: Size(box.maxWidth, pitch * widget.rows - widget.gap),
                    painter: _HeatPainter(
                      enter: _enter,
                      values: shown,
                      rows: widget.rows,
                      columns: _columns,
                      pitch: pitch,
                      config: widget,
                      empty:
                          widget.emptyColor ??
                          scheme.onSurface.withValues(alpha: 0.08),
                      ring: scheme.onSurface,
                      paper: scheme.surface,
                      focus: _last,
                      grow: grow,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.enter,
    required this.values,
    required this.rows,
    required this.columns,
    required this.pitch,
    required this.config,
    required this.empty,
    required this.ring,
    required this.paper,
    required this.focus,
    required this.grow,
  }) : super(repaint: enter);

  final Animation<double> enter;
  final List<double> values;
  final int rows;
  final int columns;
  final double pitch;
  final HeatGrid config;
  final Color empty;
  final Color ring;
  final Color paper;
  final int focus;
  final double grow;

  Color _shade(double v) => v <= 0
      ? empty
      : Color.lerp(
          empty,
          Color.lerp(config.lowColor, config.highColor, v),
          math.min(1, v * 12),
        )!;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = pitch - config.gap;
    final corner = Radius.circular(math.min(config.radius, cell / 2));
    final span = columns + rows;
    final fill = Paint();
    Rect at(int i) =>
        Rect.fromLTWH((i ~/ rows) * pitch, (i % rows) * pitch, cell, cell);
    for (var i = 0; i < values.length; i++) {
      final wave = (i ~/ rows + i % rows) / span * 0.62;
      final t = config.curve.transform(
        ((enter.value - wave) / 0.38).clamp(0.0, 1.0),
      );
      final tint = ((enter.value - wave - 0.08) / 0.3).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final box = at(i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: box.center,
            width: cell * t,
            height: cell * t,
          ),
          corner,
        ),
        fill..color = Color.lerp(empty, _shade(values[i]), tint)!,
      );
    }
    if (grow > 0.01 && focus < values.length) {
      final box = at(focus).inflate(5 * grow);
      final shape = RRect.fromRectAndRadius(box, corner);
      canvas
        ..drawRRect(shape.inflate(3 * grow), Paint()..color = ring)
        ..drawRRect(shape.inflate(1 * grow), Paint()..color = paper)
        ..drawRRect(shape, Paint()..color = _shade(values[focus]));
    }
  }

  @override
  bool shouldRepaint(_HeatPainter old) => true;
}
