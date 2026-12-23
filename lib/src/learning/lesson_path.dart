import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A winding trail of lessons. Finishing one paints the way to the next, which
/// unlocks when the paint arrives.
class LessonPath extends StatefulWidget {
  /// Creates a trail.
  const LessonPath({
    super.key,
    required this.icons,
    required this.labels,
    required this.current,
    this.onTap,
    this.spacing = 86,
    this.sway = 84,
    this.nodeSize = 62,
    this.color,
    this.lockedColor,
    this.duration = const Duration(milliseconds: 1000),
  });

  /// Icon of each lesson, top to bottom.
  final List<IconData> icons;

  /// Name of each lesson.
  final List<String> labels;

  /// Index of the lesson to do next. Earlier ones are finished.
  final int current;

  /// Called with an unlocked lesson.
  final ValueChanged<int>? onTap;

  /// Vertical distance between lessons.
  final double spacing;

  /// How far the trail swings from the centre.
  final double sway;

  /// Diameter of a lesson.
  final double nodeSize;

  /// Colour of the finished trail. Defaults to primary.
  final Color? color;

  /// Colour of locked lessons.
  final Color? lockedColor;

  /// Time to reach the next lesson and unlock it.
  final Duration duration;

  @override
  State<LessonPath> createState() => _LessonPathState();
}

class _LessonPathState extends State<LessonPath>
    with SingleTickerProviderStateMixin {
  late final AnimationController _walk = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  late double _from = widget.current.toDouble();

  double get _at =>
      _from +
      (widget.current - _from) *
          const Interval(
            0,
            0.6,
            curve: Curves.easeInOutCubic,
          ).transform(_walk.value);

  @override
  void didUpdateWidget(LessonPath oldWidget) {
    super.didUpdateWidget(oldWidget);
    _walk.duration = widget.duration;
    if (oldWidget.current == widget.current) return;
    _from =
        _from +
        (oldWidget.current - _from) *
            const Interval(
              0,
              0.6,
              curve: Curves.easeInOutCubic,
            ).transform(_walk.value);
    Motion.play(context, _walk);
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.icons.length == widget.labels.length, 'One label per lesson');
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    final locked =
        widget.lockedColor ??
        Color.lerp(scheme.surface, scheme.onSurface, 0.16)!;
    final n = widget.icons.length;
    final size = widget.nodeSize;
    return LayoutBuilder(
      builder: (context, box) {
        final middle = box.maxWidth / 2;
        final sway = math.min(widget.sway, middle - size / 2 - 8);
        Offset spot(double i) => Offset(
          middle + math.sin(i * math.pi / 2) * sway,
          size / 2 + 8 + i * widget.spacing,
        );
        return SizedBox(
          height: size + 16 + widget.spacing * math.max(0, n - 1),
          child: AnimatedBuilder(
            animation: _walk,
            builder: (context, _) {
              final at = _at;
              return CustomPaint(
                painter: _TrailPainter(spot, n - 1, at, color, locked),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < n; i++)
                      Positioned(
                        left: spot(i.toDouble()).dx - size / 2,
                        top: spot(i.toDouble()).dy - size / 2,
                        child: _node(i, at, color, locked, scheme),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _node(
    int i,
    double at,
    Color color,
    Color locked,
    ColorScheme scheme,
  ) {
    final open = i <= widget.current;
    final done = i < widget.current;
    // How long ago the paint got here.
    final reached = at >= i - 0.001;
    final fresh = i == widget.current && _from < i;
    final pop = fresh ? const Interval(0.58, 1).transform(_walk.value) : 1.0;
    final spring = fresh
        ? const SpringCurve(damping: 0.42).transform(pop)
        : 1.0;
    final lit = reached ? pop.clamp(0.0, 1.0) : 0.0;
    final size = widget.nodeSize;
    final paint = Color.lerp(
      locked,
      color,
      done && reached ? 1 : math.min(1, lit * 5),
    )!;
    return Semantics(
      button: open && widget.onTap != null,
      label: widget.labels[i],
      value: done ? 'Finished' : (open ? 'Next' : 'Locked'),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: open && widget.onTap != null ? () => widget.onTap!(i) : null,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: i == widget.current ? _RingPainter(color, lit, pop) : null,
            child: Transform.scale(
              scale: 0.86 + 0.14 * (reached ? spring : 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: paint,
                  boxShadow: [
                    BoxShadow(
                      color: Color.lerp(paint, Colors.black, 0.24)!,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(
                  done
                      ? Icons.check_rounded
                      : (lit > 0 ? widget.icons[i] : Icons.lock_rounded),
                  size: size * 0.44,
                  color: Color.lerp(
                    scheme.onSurfaceVariant,
                    scheme.onPrimary,
                    done ? 1 : math.min(1, lit * 5),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.shown, this.burst);
  final Color color;
  final double shown;
  final double burst;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown <= 0) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c + const Offset(0, 2),
      r + 7 * math.min(1, shown * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: 0.4 * math.min(1, shown * 2)),
    );
    if (burst < 1) {
      final t = Curves.easeOutCubic.transform(burst);
      for (var i = 0; i < 10; i++) {
        final d = Offset.fromDirection(i * math.pi / 5 + 0.3);
        canvas.drawCircle(
          c + d * (r + 26 * t),
          3.4 * (1 - t),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.shown != shown || old.burst != burst || old.color != color;
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.spot, this.last, this.at, this.color, this.locked);
  final Offset Function(double) spot;
  final int last;
  final double at;
  final Color color;
  final Color locked;

  @override
  void paint(Canvas canvas, Size size) {
    if (last < 1) return;
    Path part(double from, double to) {
      final start = spot(from);
      final path = Path()..moveTo(start.dx, start.dy);
      final steps = math.max(1, ((to - from) * 16).ceil());
      for (var i = 1; i <= steps; i++) {
        final p = spot(from + (to - from) * i / steps);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(part(0, last.toDouble()), pen..color = locked);
    if (at > 0) canvas.drawPath(part(0, at), pen..color = color);
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.at != at || old.color != color || old.locked != locked;
}
