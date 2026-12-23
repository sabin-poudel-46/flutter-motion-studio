import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Pull-to-refresh in which a drop stretches from the top edge and breaks off.
class LiquidRefresh extends StatefulWidget {
  /// Creates a refresh wrapper around a scrollable [child].
  const LiquidRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.triggerDistance = 96,
    this.holdExtent = 72,
    this.color,
    this.indicatorColor,
    this.semanticLabel = 'Refresh',
  });

  /// Does the work. The list stays open until the future completes.
  final Future<void> Function() onRefresh;

  /// A scrollable, such as a [ListView].
  final Widget child;

  /// Pull distance that commits to refreshing.
  final double triggerDistance;

  /// Height kept open while refreshing.
  final double holdExtent;

  /// Liquid colour. Defaults to primary.
  final Color? color;

  /// Spinner colour. Defaults to on-primary.
  final Color? indicatorColor;

  /// Announced while refreshing.
  final String semanticLabel;

  @override
  State<LiquidRefresh> createState() => _LiquidRefreshState();
}

class _LiquidRefreshState extends State<LiquidRefresh>
    with TickerProviderStateMixin {
  final ValueNotifier<double> _pull = ValueNotifier(0);
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 420),
  );
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _dragging = false;
  bool _refreshing = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    final wasDragging = _dragging;
    if (n is ScrollStartNotification) _dragging = n.dragDetails != null;
    if (n is ScrollUpdateNotification) _dragging = n.dragDetails != null;
    if (n is ScrollEndNotification) _dragging = false;
    final over = math.max(0.0, n.metrics.minScrollExtent - n.metrics.pixels);
    // The finger has just lifted with the drop fully stretched.
    if (wasDragging && !_dragging && _pull.value >= widget.triggerDistance) {
      _refresh();
    }
    _pull.value = over;
    return false;
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    _hold.value = 1;
    Motion.loop(context, _spin);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        if (Motion.reduced(context)) {
          _hold.value = 0;
        } else {
          await _hold.reverse().orCancel.catchError((_) {});
        }
        if (mounted) {
          _spin.stop();
          setState(() => _refreshing = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _pull.dispose();
    _hold.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: _refreshing,
      label: _refreshing ? widget.semanticLabel : null,
      child: ClipRect(
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ScrollConfiguration(
                // The effect needs overscroll, so every platform bounces here.
                behavior: ScrollConfiguration.of(context).copyWith(
                  overscroll: false,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                ),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pull, _hold]),
                  child: widget.child,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(
                      0,
                      math.max(
                        0,
                        widget.holdExtent *
                                MotionCurves.move.transform(_hold.value) -
                            _pull.value,
                      ),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: widget.triggerDistance * 1.6,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DropPainter(
                    pull: _pull,
                    hold: _hold,
                    spin: _spin,
                    refreshing: _refreshing,
                    trigger: widget.triggerDistance,
                    rest: widget.holdExtent / 2,
                    color: widget.color ?? scheme.primary,
                    ink: widget.indicatorColor ?? scheme.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  _DropPainter({
    required this.pull,
    required this.hold,
    required this.spin,
    required this.refreshing,
    required this.trigger,
    required this.rest,
    required this.color,
    required this.ink,
  }) : super(repaint: Listenable.merge([pull, hold, spin]));

  final ValueNotifier<double> pull;
  final Animation<double> hold;
  final Animation<double> spin;
  final bool refreshing;
  final double trigger;
  final double rest;
  final Color color;
  final Color ink;

  static const _radius = 19.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final paint = Paint()..color = color;
    if (refreshing) {
      final p = hold.value;
      final y =
          math.max(rest, math.min(pull.value - _radius - 8, rest * 2)) * p -
          _radius * 1.5 * (1 - p);
      canvas.drawCircle(Offset(cx, y), _radius * (0.4 + 0.6 * p), paint);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, y), radius: _radius * 0.48 * p),
        spin.value * math.pi * 2,
        math.pi * 1.35,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = ink,
      );
      return;
    }
    final t = (pull.value / trigger).clamp(0.0, 1.0);
    if (t <= 0.02) return;
    // The neck thins as the drop falls, so the break feels inevitable.
    final r = _radius * (0.55 + 0.45 * t);
    final y = pull.value.clamp(0.0, trigger * 1.25) * 0.72 - r * 0.6;
    final mouth = 46 * (1 - 0.35 * t);
    final neck = r * (1 - 0.82 * t * t);
    if (t < 1) {
      canvas.drawPath(
        Path()
          ..moveTo(cx - mouth, 0)
          ..cubicTo(cx - neck, 0, cx - neck, y * 0.5, cx - r, y)
          ..lineTo(cx + r, y)
          ..cubicTo(cx + neck, y * 0.5, cx + neck, 0, cx + mouth, 0)
          ..close(),
        paint,
      );
    } else {
      // Broken off: what is left of the neck recoils to the edge.
      canvas.drawPath(
        Path()
          ..moveTo(cx - 28, 0)
          ..quadraticBezierTo(cx, 14, cx + 28, 0)
          ..close(),
        paint,
      );
    }
    canvas.drawCircle(Offset(cx, y), r, paint);
    final a = -math.pi / 2 + t * math.pi * 1.4;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, y), radius: r * 0.48),
      a,
      math.pi * 1.35 * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = ink.withValues(alpha: t),
    );
  }

  @override
  bool shouldRepaint(_DropPainter old) =>
      old.refreshing != refreshing || old.color != color || old.ink != ink;
}
