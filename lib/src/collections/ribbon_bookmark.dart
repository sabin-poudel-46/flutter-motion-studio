import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A ribbon that falls over the top of a page and swings to rest, or slips back
/// up when the place is given up.
class RibbonBookmark extends StatefulWidget {
  /// Lays a ribbon over [child].
  const RibbonBookmark({
    super.key,
    required this.child,
    required this.marked,
    required this.onChanged,
    this.color = const Color(0xFFC2362F),
    this.width = 24,
    this.length = 82,
    this.right = 26,
    this.softness = 1,
    this.semanticLabel = 'Bookmark this page',
  });

  /// The page.
  final Widget child;

  /// Whether the ribbon is down.
  final bool marked;

  /// Called with the opposite state when the corner is tapped.
  final ValueChanged<bool> onChanged;

  /// Ribbon colour.
  final Color color;

  /// Ribbon width.
  final double width;

  /// Length that hangs over the page.
  final double length;

  /// Distance from the right edge.
  final double right;

  /// How loosely it swings.
  final double softness;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<RibbonBookmark> createState() => _RibbonBookmarkState();
}

class _RibbonBookmarkState extends State<RibbonBookmark>
    with SingleTickerProviderStateMixin {
  static const _joints = 9;
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  // Sideways lean of each joint.
  final List<double> _lean = List.filled(_joints, 0);
  final List<double> _speed = List.filled(_joints, 0);
  late double _drop = widget.marked ? 1 : 0;
  double _fall = 0;
  double _owed = 0;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(RibbonBookmark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marked == widget.marked) return;
    if (Motion.reduced(context)) {
      _ticker.stop();
      _drop = widget.marked ? 1 : 0;
      _fall = 0;
      _lean.fillRange(0, _joints, 0);
      _speed.fillRange(0, _joints, 0);
      _frame.value++;
      return;
    }
    // Never falls dead straight.
    for (var i = 0; i < _joints; i++) {
      _speed[i] += (widget.marked ? 4.2 : -2) * widget.softness;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    _owed += ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    while (_owed >= 1 / 240) {
      _step(1 / 240);
      _owed -= 1 / 240;
    }
    final goal = widget.marked ? 1.0 : 0.0;
    var calm = (_drop - goal).abs() < 0.002 && _fall.abs() < 0.02;
    for (var i = 0; i < _joints; i++) {
      calm &= _lean[i].abs() < 0.004 && _speed[i].abs() < 0.03;
    }
    if (calm) {
      _drop = goal;
      _fall = 0;
      _lean.fillRange(0, _joints, 0);
      _speed.fillRange(0, _joints, 0);
      _ticker.stop();
    }
    _frame.value++;
  }

  void _step(double dt) {
    final goal = widget.marked ? 1.0 : 0.0;
    _fall +=
        ((goal - _drop) * (widget.marked ? 150 : 210) -
            _fall * (widget.marked ? 15 : 27)) *
        dt;
    _drop = math.max(0, _drop + _fall * dt);
    for (var i = 0; i < _joints; i++) {
      // Pulled by both neighbours, so a swing travels but never grows.
      final above = i == 0 ? 0.0 : _lean[i - 1];
      final below = i == _joints - 1 ? _lean[i] : _lean[i + 1];
      _speed[i] +=
          ((above + below - 2 * _lean[i]) * 800 -
              _lean[i] * 26 -
              _speed[i] * 4.4) *
          dt;
      _lean[i] += _speed[i] * dt;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = math.max(48.0, widget.width + 20);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _RibbonPainter(this, widget)),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: math.max(0, widget.right + widget.width / 2 - target / 2),
          width: target,
          height: math.max(48, widget.length * 0.7),
          child: Semantics(
            button: true,
            toggled: widget.marked,
            label: widget.semanticLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onChanged(!widget.marked),
            ),
          ),
        ),
      ],
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.state, this.config) : super(repaint: state._frame);
  final _RibbonBookmarkState state;
  final RibbonBookmark config;

  @override
  void paint(Canvas canvas, Size size) {
    final w = config.width;
    final x = size.width - config.right - w;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    // A stub stays in view, so the place to tap is never a secret.
    const stub = 15.0;
    final long = stub + (config.length - stub) * state._drop;
    const n = _RibbonBookmarkState._joints;
    final piece = long / n;
    final left = <Offset>[Offset(x, -2)];
    final right = <Offset>[Offset(x + w, -2)];
    var at = Offset(x + w / 2, 0);
    for (var i = 0; i < n; i++) {
      final a = state._lean[i] * 0.55 * math.min(1, state._drop);
      at += Offset(math.sin(a), math.cos(a)) * piece;
      final across = Offset(math.cos(a), -math.sin(a)) * (w / 2);
      left.add(at - across);
      right.add(at + across);
    }
    // Swallowtail cut into the last stretch.
    final notch =
        at - Offset(math.sin(state._lean[n - 1] * 0.55), 1) * (w * 0.4);
    final shape = Path()..moveTo(left.first.dx, left.first.dy);
    for (final p in left.skip(1)) {
      shape.lineTo(p.dx, p.dy);
    }
    shape.lineTo(notch.dx, notch.dy);
    for (final p in right.reversed) {
      shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    final down = state._drop.clamp(0.0, 1.0);
    final color = Color.lerp(
      config.color.withValues(alpha: 0.45),
      config.color,
      down,
    )!;
    canvas.drawShadow(
      shape,
      Colors.black.withValues(alpha: down),
      3 * down,
      true,
    );
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color.lerp(color, Colors.black, 0.12)!,
            color,
            Color.lerp(color, Colors.white, 0.16)!,
            color,
          ],
          stops: const [0, 0.3, 0.62, 1],
        ).createShader(Rect.fromLTWH(x, 0, w, long)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.config != config;
}
