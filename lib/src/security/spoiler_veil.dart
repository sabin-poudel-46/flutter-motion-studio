import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Covers private content in drifting dust that blows away from your finger.
///
/// This keeps content from being read over a shoulder. It does not protect
/// data: anything passed as [child] is already in memory.
class SpoilerVeil extends StatefulWidget {
  /// Creates a veil over [child].
  const SpoilerVeil({
    super.key,
    required this.child,
    required this.revealed,
    required this.onChanged,
    this.color,
    this.density = 0.09,
    this.dotSize = 1.7,
    this.radius = 8,
    this.duration = const Duration(milliseconds: 900),
    this.hiddenLabel = 'Hidden. Double tap to show',
  }) : assert(density > 0);

  /// The private content.
  final Widget child;

  /// Whether the content is visible.
  final bool revealed;

  /// Called with the opposite state when tapped.
  final ValueChanged<bool> onChanged;

  /// Dust colour. Defaults to the theme's text colour.
  final Color? color;

  /// Specks per square pixel.
  final double density;

  /// Size of a speck.
  final double dotSize;

  /// Corner radius of the veil.
  final double radius;

  /// Time to clear or cover.
  final Duration duration;

  /// Read instead of the content while it is hidden.
  final String hiddenLabel;

  @override
  State<SpoilerVeil> createState() => _SpoilerVeilState();
}

class _SpoilerVeilState extends State<SpoilerVeil>
    with TickerProviderStateMixin {
  late final Ticker _drift;
  final ValueNotifier<double> _time = ValueNotifier(0);
  double _before = 0;
  late final AnimationController _clear =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        value: widget.revealed ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) _drift.stop();
      });
  Offset? _from;

  @override
  void initState() {
    super.initState();
    _drift = createTicker(
      (t) => _time.value = _before + t.inMicroseconds / 1e6,
    );
  }

  void _sync() {
    if (Motion.reduced(context)) {
      _drift.stop();
    } else if (!_clear.isCompleted && !_drift.isActive) {
      _before = _time.value;
      _drift.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SpoilerVeil oldWidget) {
    super.didUpdateWidget(oldWidget);
    _clear.duration = widget.duration;
    if (oldWidget.revealed == widget.revealed) return;
    Motion.drive(context, _clear, widget.revealed ? 1 : 0);
    if (!widget.revealed && !Motion.reduced(context) && !_drift.isActive) {
      _before = _time.value;
      _drift.start();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    _time.dispose();
    _clear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      label: widget.revealed ? null : widget.hiddenLabel,
      hint: widget.revealed ? 'Double tap to hide' : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _from = d.localPosition,
        onTap: () => widget.onChanged(!widget.revealed),
        child: AnimatedBuilder(
          animation: _clear,
          child: ExcludeSemantics(
            excluding: !widget.revealed,
            child: widget.child,
          ),
          builder: (context, child) {
            final t = _clear.value;
            return CustomPaint(
              foregroundPainter: t >= 1
                  ? null
                  : _DustPainter(
                      _time,
                      t,
                      _from,
                      color,
                      widget.density,
                      widget.dotSize,
                      widget.radius,
                    ),
              child: t >= 1
                  ? child
                  : ClipPath(clipper: _HoleClipper(t, _from), child: child),
            );
          },
        ),
      ),
    );
  }
}

/// How far the clearing has spread at progress [t].
double _reach(double t, Offset from, Size size) {
  var far = 0.0;
  for (final corner in [
    Offset.zero,
    Offset(size.width, 0),
    Offset(0, size.height),
    Offset(size.width, size.height),
  ]) {
    far = math.max(far, (corner - from).distance);
  }
  return (far + 30) * Curves.easeOutQuad.transform(t);
}

class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper(this.t, this.from);
  final double t;
  final Offset? from;

  @override
  Path getClip(Size size) {
    final c = from ?? size.center(Offset.zero);
    // Trails the dust a little, so words never show through it.
    return Path()..addOval(
      Rect.fromCircle(
        center: c,
        radius: math.max(0, _reach(t, c, size) - 14 * (1 - t)),
      ),
    );
  }

  @override
  bool shouldReclip(_HoleClipper old) => old.t != t || old.from != from;
}

class _DustPainter extends CustomPainter {
  _DustPainter(
    this.time,
    this.t,
    this.from,
    this.color,
    this.density,
    this.dot,
    this.radius,
  ) : super(repaint: time);

  final ValueNotifier<double> time;
  final double t;
  final Offset? from;
  final Color color;
  final double density;
  final double dot;
  final double radius;

  static double _rand(int i, int salt) {
    final v = math.sin(i * 91.7 + salt * 47.3) * 24634.6345;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = from ?? size.center(Offset.zero);
    final reach = _reach(t, c, size);
    final n = (size.width * size.height * density).round().clamp(60, 6000);
    const levels = 3;
    final buffers = List.generate(levels, (_) => Float32List(n * 2));
    final counts = List.filled(levels, 0);
    final now = time.value;
    for (var i = 0; i < n; i++) {
      // Each speck lives briefly, drifts, and is reborn somewhere else.
      final clock = now * (0.35 + 0.4 * _rand(i, 1)) + _rand(i, 2);
      final life = clock % 1.0;
      final id = i + clock.floor() * 7919;
      final a = _rand(id, 3) * math.pi * 2;
      var p = Offset(
        _rand(id, 4) * size.width + math.cos(a) * 9 * life,
        _rand(id, 5) * size.height + math.sin(a) * 9 * life,
      );
      if (t > 0) {
        final away = p - c;
        final d = away.distance;
        if (d < reach) {
          // Blown outwards by the front that has just passed.
          final behind = (reach - d) / 60;
          if (behind > 1) continue;
          p += away / math.max(1, d) * 34 * behind;
        }
      }
      p = Offset(p.dx.clamp(0, size.width), p.dy.clamp(0, size.height));
      final glow = math.sin(life * math.pi) * (0.55 + 0.45 * _rand(i, 6));
      final level = (glow * levels).floor().clamp(0, levels - 1);
      final k = counts[level]++;
      buffers[level]
        ..[k * 2] = p.dx
        ..[k * 2 + 1] = p.dy;
    }
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (var l = 0; l < levels; l++) {
      if (counts[l] == 0) continue;
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.sublistView(buffers[l], 0, counts[l] * 2),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = dot
          ..color = color.withValues(alpha: color.a * (0.3 + 0.32 * l)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.t != t || old.color != color;
}
