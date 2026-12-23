import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Experience bar that carries over: fill, burst, next level, keep filling.
class LevelBar extends StatefulWidget {
  /// Creates a level bar.
  const LevelBar({
    super.key,
    required this.points,
    this.pointsPerLevel = 100,
    this.height = 26,
    this.badgeSize = 60,
    this.colors = const [Color(0xFF8B5CFF), Color(0xFF45D6FF)],
    this.trackColor,
    this.durationPerLevel = const Duration(milliseconds: 900),
    this.onLevelUp,
    this.semanticLabel = 'Level',
  }) : assert(pointsPerLevel > 0);

  /// Total points ever earned. The level is worked out from it.
  final int points;

  /// Points in each level.
  final int pointsPerLevel;

  /// Bar thickness.
  final double height;

  /// Size of the level badge.
  final double badgeSize;

  /// Gradient of the fill.
  final List<Color> colors;

  /// Colour of the empty part.
  final Color? trackColor;

  /// Time to fill one whole level.
  final Duration durationPerLevel;

  /// Called with each new level as the bar passes it.
  final ValueChanged<int>? onLevelUp;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<LevelBar> createState() => _LevelBarState();
}

class _LevelBarState extends State<LevelBar> with TickerProviderStateMixin {
  // Runs along the total, so several levels are one continuous movement.
  late final AnimationController _total = AnimationController.unbounded(
    vsync: this,
    value: widget.points / widget.pointsPerLevel,
  )..addListener(_watch);
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );
  late int _level = _at(_total.value);

  static int _at(double total) => (total + 1e-6).floor() + 1;

  void _watch() {
    final level = _at(_total.value);
    if (level == _level) return;
    final up = level > _level;
    final from = _level;
    setState(() => _level = level);
    if (!up) return;
    _burst.forward(from: 0);
    for (var l = from + 1; l <= level; l++) {
      widget.onLevelUp?.call(l);
    }
  }

  @override
  void didUpdateWidget(LevelBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final goal = widget.points / widget.pointsPerLevel;
    if (oldWidget.points == widget.points &&
        oldWidget.pointsPerLevel == widget.pointsPerLevel) {
      return;
    }
    if (Motion.reduced(context)) {
      // Building now, so the value is applied right after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _total.value = goal;
        _burst.value = 1;
      });
      return;
    }
    final way = (goal - _total.value).abs();
    _total.animateTo(
      goal,
      // Longer gains go faster per level but never crawl or race.
      duration: widget.durationPerLevel * math.max(0.45, math.sqrt(way)),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _total.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.colors.length == 2, 'Give a start and an end colour');
    final scheme = Theme.of(context).colorScheme;
    final into = widget.points % widget.pointsPerLevel;
    return Semantics(
      label:
          '${widget.semanticLabel} ${_at(widget.points / widget.pointsPerLevel)}',
      value: '$into of ${widget.pointsPerLevel} points',
      liveRegion: true,
      excludeSemantics: true,
      child: SizedBox(
        height: widget.badgeSize,
        child: AnimatedBuilder(
          animation: Listenable.merge([_total, _burst]),
          builder: (context, _) => Row(
            children: [
              CustomPaint(
                painter: _BadgePainter(_burst.value, widget.colors),
                child: SizedBox.square(
                  dimension: widget.badgeSize,
                  child: Center(
                    child: Transform.scale(
                      scale:
                          1 +
                          0.45 *
                              math.sin(_burst.value * math.pi) *
                              (1 - _burst.value),
                      child: Text(
                        '$_level',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize:
                              widget.badgeSize * (_level > 99 ? 0.3 : 0.4),
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size.fromHeight(widget.height + 24),
                    painter: _BarPainter(
                      (_total.value - (_level - 1)).clamp(0.0, 1.0),
                      _burst.value,
                      widget.height,
                      widget.colors,
                      widget.trackColor ??
                          scheme.onSurface.withValues(alpha: 0.14),
                      moving: _total.isAnimating,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(this.burst, this.colors);
  final double burst;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final pop = 1 + 0.2 * math.sin(burst * math.pi) * (1 - burst);
    // A hexagon that turns one face further with each level.
    final turn = Curves.easeOutBack.transform(burst) * math.pi / 3;
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final p =
          c +
          Offset.fromDirection(
            i * math.pi / 3 + turn - math.pi / 2,
            r * 0.9 * pop,
          );
      i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
    }
    hex.close();
    if (burst < 1) {
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6 + 0.2;
        final d = r * (0.95 + 0.85 * Curves.easeOutCubic.transform(burst));
        canvas.drawCircle(
          c + Offset.fromDirection(a, d),
          3.6 * (1 - burst),
          Paint()..color = colors[i.isEven ? 0 : 1],
        );
      }
    }
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colors[0], Color.lerp(colors[0], colors[1], 0.55)!],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas
      ..drawPath(hex, paint)
      ..drawPath(
        hex,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.16
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.burst != burst || old.colors != colors;
}

class _BarPainter extends CustomPainter {
  _BarPainter(
    this.t,
    this.burst,
    this.height,
    this.colors,
    this.track, {
    required this.moving,
  });
  final double t;
  final double burst;
  final double height;
  final List<Color> colors;
  final Color track;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTWH(
      0,
      (size.height - height) / 2,
      size.width,
      height,
    );
    final r = Radius.circular(height / 2);
    final whole = RRect.fromRectAndRadius(box, r);
    canvas.drawRRect(whole, Paint()..color = track);
    final fill = LinearGradient(colors: colors).createShader(box);
    // The full bar of the last level flashes away as the new one begins.
    if (burst < 0.5) {
      final p = burst * 2;
      canvas.drawRRect(
        whole.inflate(5 * p),
        Paint()
          ..shader = fill
          ..colorFilter = ColorFilter.mode(
            Colors.white.withValues(alpha: 0.5 * (1 - p)),
            BlendMode.srcATop,
          )
          ..color = Colors.white.withValues(alpha: 1 - p),
      );
    }
    if (t <= 0) return;
    canvas
      ..save()
      ..clipRRect(whole);
    final w = math.max(height, size.width * t);
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        box.left - math.max(0, height - size.width * t),
        box.top,
        w,
        height,
      ),
      r,
    );
    canvas
      ..drawRRect(bar, Paint()..shader = fill)
      ..drawRRect(
        RRect.fromLTRBR(
          bar.left + 8,
          bar.top + height * 0.2,
          math.max(bar.left + 9, bar.right - 10),
          bar.top + height * 0.36,
          const Radius.circular(4),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
    if (moving) {
      canvas.drawCircle(
        Offset(bar.right - height / 2, box.center.dy),
        height * 0.3,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) => true;
}
