import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A medal that spins from its locked face to its unlocked face.
class AchievementBadge extends StatefulWidget {
  /// Creates an achievement medal.
  const AchievementBadge({
    super.key,
    required this.unlocked,
    required this.icon,
    this.size = 148,
    this.colors = const [Color(0xFFFFD36E), Color(0xFFF08A24)],
    this.duration = const Duration(milliseconds: 1700),
    this.semanticLabel = 'Achievement',
    this.onRevealed,
  });

  /// Whether the medal has been earned.
  final bool unlocked;

  /// Icon on the unlocked face.
  final IconData icon;

  /// Medal diameter.
  final double size;

  /// Gradient of the unlocked face, light to dark.
  final List<Color> colors;

  /// Length of the unlock sequence.
  final Duration duration;

  /// Name announced to assistive technology.
  final String semanticLabel;

  /// Called when the sequence has finished.
  final VoidCallback? onRevealed;

  @override
  State<AchievementBadge> createState() => _AchievementBadgeState();
}

class _AchievementBadgeState extends State<AchievementBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        value: widget.unlocked ? 1 : 0,
      )..addStatusListener((status) {
        if (status.isCompleted) Motion.report(widget.onRevealed);
      });

  @override
  void didUpdateWidget(AchievementBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.unlocked == widget.unlocked) return;
    widget.unlocked ? Motion.play(context, _controller) : _controller.value = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_controller.value);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = widget.size;
    final locked = _Medal(
      icon: Icons.lock_rounded,
      size: size,
      colors: [scheme.surfaceContainerHighest, scheme.outlineVariant],
      foreground: scheme.onSurfaceVariant,
    );
    final front = _Medal(
      icon: widget.icon,
      size: size,
      colors: widget.colors,
      foreground: Colors.white,
    );
    return Semantics(
      label: widget.semanticLabel,
      value: widget.unlocked ? 'Unlocked' : 'Locked',
      image: true,
      child: SizedBox.square(
        dimension: size * 1.7,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final rattle =
                math.sin(_at(0, 0.24) * math.pi * 7) * 0.09 * _at(0, 0.24);
            final turn = _at(0.22, 0.78, const Cubic(0.3, 0, 0.1, 1));
            final angle = math.pi * 3 * turn;
            final showFront = turn > 0 && math.cos(angle) < 0;
            final lift = math.sin(_at(0.18, 0.72, Curves.easeOut) * math.pi);
            final shine = _at(0.74, 1, Curves.easeInOut);
            return Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RaysPainter(
                      _at(0.5, 1, Curves.easeOutCubic),
                      widget.colors,
                      size / 2,
                    ),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateZ(_controller.value < 0.24 ? rattle : 0)
                    ..rotateY(angle)
                    ..scaleByDouble(1 + 0.14 * lift, 1 + 0.14 * lift, 1, 1),
                  child: showFront || turn == 1
                      ? Transform.flip(flipX: true, child: _shine(front, shine))
                      : locked,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _shine(Widget child, double t) => t <= 0 || t >= 1
      ? child
      : ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(-3 + 4 * t, -1),
            end: Alignment(-1 + 4 * t, 1),
            colors: const [
              Color(0x00FFFFFF),
              Color(0xB3FFFFFF),
              Color(0x00FFFFFF),
            ],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(rect),
          child: child,
        );
}

class _Medal extends StatelessWidget {
  const _Medal({
    required this.icon,
    required this.size,
    required this.colors,
    required this.foreground,
  });

  final IconData icon;
  final double size;
  final List<Color> colors;
  final Color foreground;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MedalPainter(colors),
    child: SizedBox.square(
      dimension: size,
      child: Icon(icon, size: size * 0.4, color: foreground),
    ),
  );
}

class _MedalPainter extends CustomPainter {
  _MedalPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    // Scalloped edge: a circle modulated by twelve soft lobes.
    final edge = Path();
    for (var i = 0; i <= 240; i++) {
      final a = i / 240 * math.pi * 2;
      final p =
          c + Offset.fromDirection(a, outer * (0.95 + 0.05 * math.cos(a * 12)));
      i == 0 ? edge.moveTo(p.dx, p.dy) : edge.lineTo(p.dx, p.dy);
    }
    final rect = Offset.zero & size;
    canvas
      ..drawPath(
        edge,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(rect),
      )
      ..drawCircle(
        c,
        outer * 0.74,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomRight,
            end: Alignment.topLeft,
            colors: colors,
          ).createShader(rect),
      );
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.colors != colors;
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.t, this.colors, this.radius);

  final double t;
  final List<Color> colors;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 16; i++) {
      final long = i.isEven;
      final dir = Offset.fromDirection(math.pi * 2 * i / 16 + 0.2);
      final reach = radius * (long ? 0.66 : 0.46);
      final head = radius * 1.02 + reach * t;
      final tail = radius * 1.02 + reach * t * t;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: 1 - t * t)
        ..strokeWidth = radius * 0.055
        ..strokeCap = StrokeCap.round;
      if (long) {
        canvas.drawLine(c + dir * tail, c + dir * head, paint);
      } else {
        canvas.drawCircle(c + dir * head, radius * 0.05 * (1.2 - t), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t || old.colors != colors;
}
