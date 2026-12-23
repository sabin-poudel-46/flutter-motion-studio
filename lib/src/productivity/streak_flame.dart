import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A flame that burns while a streak is alive and goes out in a curl of smoke.
class StreakFlame extends StatefulWidget {
  /// Creates a flame.
  const StreakFlame({
    super.key,
    required this.lit,
    this.count,
    this.size = 170,
    this.colors = const [
      Color(0xFFF2542D),
      Color(0xFFFF9B2F),
      Color(0xFFFFE08A),
    ],
    this.unlitColor,
    this.countStyle,
    this.liveliness = 1,
    this.semanticLabel = 'Streak',
  });

  /// Whether it burns.
  final bool lit;

  /// Days, shown in the heart of the flame. Raising it makes the flame leap.
  final int? count;

  /// Height of the flame.
  final double size;

  /// Outer, middle and inner colours.
  final List<Color> colors;

  /// Colour of the ember left when it is out.
  final Color? unlitColor;

  /// Style of the count.
  final TextStyle? countStyle;

  /// How restless the flame is.
  final double liveliness;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  late double _heat = widget.lit ? 1 : 0;
  double _leap = 0;
  double _smoke = 1;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StreakFlame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lit && !widget.lit) _smoke = 0;
    if ((!oldWidget.lit && widget.lit) ||
        (widget.count ?? 0) > (oldWidget.count ?? 0)) {
      _leap = 1;
    }
    _sync();
  }

  void _sync() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      _heat = widget.lit ? 1 : 0;
      _leap = 0;
      _smoke = 1;
    } else if (!_ticker.isActive && (widget.lit || _heat > 0 || _smoke < 1)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    final goal = widget.lit ? 1.0 : 0.0;
    _heat += (goal - _heat) * (1 - math.exp(-dt * (widget.lit ? 5 : 9)));
    _leap *= math.exp(-dt * 3.4);
    _smoke = math.min(1, _smoke + dt / 1.5);
    if (!widget.lit && _heat < 0.004 && _smoke >= 1) {
      _heat = 0;
      _ticker.stop();
    }
    _time.value += dt * (1 + _leap * 0.8);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.colors.length == 3, 'Give outer, middle and inner colours');
    final scheme = Theme.of(context).colorScheme;
    final count = widget.count;
    return Semantics(
      label: widget.semanticLabel,
      value:
          '${count == null ? '' : '$count days, '}${widget.lit ? 'alive' : 'ended'}',
      excludeSemantics: true,
      child: SizedBox(
        width: widget.size * 0.86,
        height: widget.size * 1.12,
        child: CustomPaint(
          painter: _FlamePainter(
            _time,
            this,
            widget.colors,
            widget.unlitColor ?? scheme.onSurface.withValues(alpha: 0.2),
            widget.liveliness,
            scheme.onSurfaceVariant,
          ),
          child: count == null
              ? null
              : Align(
                  alignment: const Alignment(0, 0.72),
                  child: AnimatedSwitcher(
                    duration: Motion.duration(
                      context,
                      const Duration(milliseconds: 380),
                    ),
                    switchInCurve: const SpringCurve(damping: 0.5),
                    switchOutCurve: const Interval(0.5, 1),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: a,
                      child: FadeTransition(
                        opacity: a.drive(
                          Animatable.fromCallback((v) => v.clamp(0.0, 1.0)),
                        ),
                        child: child,
                      ),
                    ),
                    child: Text(
                      '$count',
                      key: ValueKey(count),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: widget.size * 0.26,
                        height: 1,
                        letterSpacing: -1,
                        fontWeight: FontWeight.w800,
                        color: widget.lit
                            ? const Color(0xFF6B1E08)
                            : scheme.onSurfaceVariant,
                      ).merge(widget.countStyle),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter(
    this.time,
    this.flame,
    this.colors,
    this.unlit,
    this.lively,
    this.smokeColor,
  ) : super(repaint: time);

  final ValueNotifier<double> time;
  final _StreakFlameState flame;
  final List<Color> colors;
  final Color unlit;
  final double lively;
  final Color smokeColor;

  /// One tongue: a round belly that tapers to a tip swaying on its own phase.
  Path _tongue(
    double cx,
    double foot,
    double w,
    double h,
    double t,
    double seed,
  ) {
    final sway =
        (math.sin(t * 5.1 + seed) * 0.6 +
            math.sin(t * 8.3 + seed * 2.1) * 0.4) *
        w *
        0.13 *
        lively;
    final kick = math.sin(t * 6.7 + seed * 1.7) * w * 0.05 * lively;
    final tip = Offset(cx + sway * 1.5, foot - h);
    return Path()
      ..moveTo(cx, foot)
      ..cubicTo(
        cx - w * 0.62,
        foot,
        cx - w * 0.6 + kick,
        foot - h * 0.44,
        cx - w * 0.26 + sway * 0.4,
        foot - h * 0.64,
      )
      ..cubicTo(
        cx - w * 0.1 + sway * 0.5,
        foot - h * 0.76,
        tip.dx - w * 0.06,
        tip.dy + h * 0.13,
        tip.dx,
        tip.dy,
      )
      ..cubicTo(
        tip.dx + w * 0.1,
        tip.dy + h * 0.16,
        cx + w * 0.24 + sway * 0.5,
        foot - h * 0.7,
        cx + w * 0.34 + sway * 0.3,
        foot - h * 0.55,
      )
      ..cubicTo(
        cx + w * 0.6 + kick,
        foot - h * 0.36,
        cx + w * 0.58,
        foot,
        cx,
        foot,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final heat = flame._heat;
    final leap = flame._leap;
    final w = size.width;
    final foot = size.height;
    final full = size.height / 1.12;
    // Bed of ash: the same silhouette, still and grey.
    if (heat < 1) {
      canvas.drawPath(
        _tongue(w / 2, foot, w * 0.8, full * 0.78, 0, 1),
        Paint()..color = unlit.withValues(alpha: unlit.a * (1 - heat)),
      );
    }
    if (heat > 0) {
      final breath = 1 + 0.025 * math.sin(t * 7) * lively + 0.12 * leap;
      for (final (i, (sw, sh, seed)) in const [
        (1.0, 1.0, 1.0),
        (0.72, 0.72, 2.6),
        (0.5, 0.46, 4.4),
      ].indexed) {
        final grow = Curves.easeOut.transform(
          ((heat - 0.1 * i) / (1 - 0.1 * i)).clamp(0.0, 1.0),
        );
        if (grow <= 0) continue;
        canvas.drawPath(
          _tongue(
            w / 2,
            foot - full * 0.02 * i,
            w * 0.86 * sw * (0.6 + 0.4 * grow),
            full * 0.99 * sh * breath * grow,
            t + i * 0.7,
            seed,
          ),
          Paint()..color = colors[i],
        );
      }
      // Sparks climb only when it leaps.
      if (leap > 0.02) {
        for (var i = 0; i < 9; i++) {
          final p = 1 - leap;
          final a = i * 2.4;
          final x = w / 2 + math.sin(a) * w * (0.16 + 0.34 * p);
          final y = foot - full * (0.35 + 0.72 * p * (0.6 + 0.4 * math.cos(a)));
          canvas.drawCircle(
            Offset(x, y),
            3.6 * leap,
            Paint()..color = colors[1].withValues(alpha: math.min(1, leap * 2)),
          );
        }
      }
    }
    final s = flame._smoke;
    if (s < 1) {
      final rise = Curves.easeOut.transform(s);
      final path = Path();
      for (var i = 0; i <= 18; i++) {
        final k = i / 18;
        final y =
            foot - full * (0.72 * (0.25 + rise * 0.75) * k + 0.28 + rise * 0.1);
        final x = w / 2 + math.sin(k * 6 - s * 7) * w * 0.09 * k * (0.5 + rise);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5 + 7 * rise
          ..color = smokeColor.withValues(alpha: 0.4 * math.sin(s * math.pi)),
      );
    }
  }

  @override
  bool shouldRepaint(_FlamePainter old) => true;
}
