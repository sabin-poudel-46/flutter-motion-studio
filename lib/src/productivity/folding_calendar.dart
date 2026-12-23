import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// A month that folds down to the chosen week, following your finger.
class FoldingCalendar extends StatefulWidget {
  /// Creates a calendar for one month.
  const FoldingCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.onSelected,
    required this.expanded,
    required this.onExpandedChanged,
    this.marked = const {},
    this.title,
    this.rowHeight = 44,
    this.color,
    this.onColor,
    this.spring,
  });

  /// Any day in the month to show. Weeks start on Monday.
  final DateTime month;

  /// Selected day.
  final DateTime selected;

  /// Called with a tapped day.
  final ValueChanged<DateTime> onSelected;

  /// Whether the whole month is open.
  final bool expanded;

  /// Called when a drag or tap opens or closes it.
  final ValueChanged<bool> onExpandedChanged;

  /// Days of the month with a dot.
  final Set<int> marked;

  /// Shown above the weekdays.
  final Widget? title;

  /// Height of a week. At least 44 keeps days easy to hit.
  final double rowHeight;

  /// Colour of the selected day. Defaults to primary.
  final Color? color;

  /// Text colour on the selected day.
  final Color? onColor;

  /// Spring of the fold.
  final SpringDescription? spring;

  @override
  State<FoldingCalendar> createState() => _FoldingCalendarState();
}

class _FoldingCalendarState extends State<FoldingCalendar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open = AnimationController.unbounded(
    vsync: this,
    value: widget.expanded ? 1 : 0,
  );

  DateTime get _first => DateTime(widget.month.year, widget.month.month);
  int get _lead => _first.weekday - 1;
  int get _days => DateTime(widget.month.year, widget.month.month + 1, 0).day;
  int get _weeks => ((_lead + _days) / 7).ceil();
  bool get _here =>
      widget.selected.year == widget.month.year &&
      widget.selected.month == widget.month.month;
  int get _week => _here ? (_lead + widget.selected.day - 1) ~/ 7 : 0;

  void _go({required bool open, double velocity = 0}) {
    final target = open ? 1.0 : 0.0;
    if (Motion.reduced(context)) {
      _open.value = target;
      return;
    }
    _open.animateWith(
      SpringSimulation(
        widget.spring ??
            SpringDescription.withDurationAndBounce(
              duration: const Duration(milliseconds: 420),
              bounce: 0.1,
            ),
        _open.value,
        target,
        velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  void didUpdateWidget(FoldingCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded) {
      _go(open: widget.expanded, velocity: _open.velocity);
    }
  }

  double get _travel => widget.rowHeight * math.max(1, _weeks - 1);

  bool _leaving = false;

  @override
  void activate() {
    super.activate();
    _leaving = false;
  }

  @override
  void deactivate() {
    _leaving = true;
    super.deactivate();
  }

  void _release(double velocity) {
    // A drag is also called off when the calendar is taken away under it.
    if (_leaving) return;
    final v = velocity / _travel;
    final open = v.abs() > 0.8 ? v > 0 : _open.value > 0.5;
    if (open == widget.expanded) {
      _go(open: open, velocity: v);
    } else {
      // The parent answers with a new value, which starts the spring.
      widget.onExpandedChanged(open);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final row = widget.rowHeight;
    final quiet = TextStyle(
      fontSize: 13,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (d) => _open.value =
          (_open.value + d.primaryDelta! / _travel).clamp(-0.04, 1.06),
      onVerticalDragEnd: (d) => _release(d.primaryVelocity ?? 0),
      onVerticalDragCancel: () => _release(0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?widget.title,
          ExcludeSemantics(
            child: Row(
              children: [
                for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: quiet,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          AnimatedBuilder(
            animation: _open,
            builder: (context, _) {
              final t = _open.value;
              return SizedBox(
                height: math.max(row, lerpDouble(row, row * _weeks, t)!),
                child: ClipRect(
                  child: Stack(
                    children: [
                      for (var w = 0; w < _weeks; w++)
                        if (w != _week) _buildWeek(w, t, scheme),
                      // The chosen week is on top and only slides.
                      _buildWeek(_week, t, scheme),
                    ],
                  ),
                ),
              );
            },
          ),
          Semantics(
            button: true,
            expanded: widget.expanded,
            label: widget.expanded ? 'Show one week' : 'Show whole month',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onExpandedChanged(!widget.expanded),
              child: SizedBox(
                height: 44,
                child: AnimatedBuilder(
                  animation: _open,
                  builder: (context, _) => CustomPaint(
                    painter: _HandlePainter(
                      _open.value.clamp(0, 1),
                      scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeek(int w, double t, ColorScheme scheme) {
    final row = widget.rowHeight;
    final mine = w == _week;
    final away = (w - _week).abs();
    // Weeks nearest the chosen one are the last to be covered.
    final seen = mine
        ? 1.0
        : ((t - 0.12 * (_weeks - away) / _weeks) / 0.6).clamp(0.0, 1.0);
    if (seen <= 0) return const SizedBox();
    final y = mine
        ? row * w * t
        : row * w * t + (w > _week ? 1 : -1) * row * 0.25 * (1 - seen);
    return Positioned(
      left: 0,
      right: 0,
      top: y,
      height: row,
      child: Opacity(
        opacity: seen,
        child: IgnorePointer(
          ignoring: !mine && !widget.expanded,
          child: ExcludeSemantics(
            excluding: !mine && !widget.expanded,
            child: Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(child: _buildDay(w * 7 + d - _lead + 1, scheme)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDay(int day, ColorScheme scheme) {
    if (day < 1 || day > _days) return const SizedBox();
    final on = _here && day == widget.selected.day;
    final color = widget.color ?? scheme.primary;
    return Semantics(
      button: true,
      selected: on,
      label: '$day${widget.marked.contains(day) ? ', has events' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelected(
          DateTime(widget.month.year, widget.month.month, day),
        ),
        child: SpringBuilder(
          value: on ? 1 : 0,
          spring: on ? MotionSprings.bouncy : MotionSprings.smooth,
          builder: (context, s, _) => CustomPaint(
            painter: _DayPainter(
              s,
              color,
              dot: widget.marked.contains(day),
              dotColor: Color.lerp(
                color,
                widget.onColor ?? scheme.onPrimary,
                s.clamp(0, 1),
              )!,
            ),
            child: Center(
              child: Text(
                '$day',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.2,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: Color.lerp(
                    scheme.onSurface,
                    widget.onColor ?? scheme.onPrimary,
                    s.clamp(0, 1),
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

class _DayPainter extends CustomPainter {
  _DayPainter(this.t, this.color, {required this.dot, required this.dotColor});
  final double t;
  final Color color;
  final bool dot;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (t > 0) {
      canvas.drawCircle(
        c,
        math.min(size.width, size.height) / 2 * 0.9 * t,
        Paint()..color = color,
      );
    }
    if (dot) {
      canvas.drawCircle(
        c + const Offset(0, 12.5),
        2,
        Paint()..color = dotColor,
      );
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) =>
      old.t != t ||
      old.color != color ||
      old.dot != dot ||
      old.dotColor != dotColor;
}

/// A bar that bends into an arrow pointing where the calendar will go.
class _HandlePainter extends CustomPainter {
  _HandlePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final bend = 4.5 * (1 - 2 * t);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 13, c.dy - bend / 2)
        ..lineTo(c.dx, c.dy + bend / 2)
        ..lineTo(c.dx + 13, c.dy - bend / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_HandlePainter old) => old.t != t || old.color != color;
}
