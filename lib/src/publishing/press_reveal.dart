import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A roller that turns a draft into the finished page. It is exactly as far
/// down as the work is, and only leaves once everything is done.
class PressReveal extends StatelessWidget {
  /// Creates a press.
  const PressReveal({
    super.key,
    required this.progress,
    required this.draft,
    required this.finished,
    this.rollerHeight = 26,
    this.overhang = 12,
    this.rollerColor = const Color(0xFF3B3350),
    this.inkColor = const Color(0xFF8C6FE0),
    this.spring,
    this.onDone,
    this.semanticLabel = 'Publishing',
  });

  /// Real progress of the work, from 0 to 1.
  final double progress;

  /// The page before.
  final Widget draft;

  /// The page after, at the same size.
  final Widget finished;

  /// Height of the roller.
  final double rollerHeight;

  /// How far the roller sticks out on each side.
  final double overhang;

  /// Colour of the roller.
  final Color rollerColor;

  /// Colour of the ink on the roller.
  final Color inkColor;

  /// Spring that follows [progress]. Defaults to [MotionSprings.smooth].
  final SpringDescription? spring;

  /// Called when the roller has reached the end.
  final VoidCallback? onDone;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final goal = progress.clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: semanticLabel,
      value: '${(goal * 100).round()}%',
      child: SpringBuilder(
        value: goal,
        spring: spring ?? MotionSprings.smooth,
        onSettled: () {
          if (progress >= 1) Motion.report(onDone);
        },
        builder: (context, p, _) {
          final t = p.clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              ExcludeSemantics(
                excluding: goal >= 1,
                child: ClipRect(clipper: _Below(t), child: draft),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  excluding: goal < 1,
                  child: ClipRect(
                    clipper: _Above(t),
                    child: RepaintBoundary(child: finished),
                  ),
                ),
              ),
              Positioned(
                left: -overhang,
                right: -overhang,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RollerPainter(
                      t,
                      rollerHeight,
                      overhang,
                      rollerColor,
                      inkColor,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Above extends CustomClipper<Rect> {
  _Above(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height * t);

  @override
  bool shouldReclip(_Above old) => old.t != t;
}

class _Below extends CustomClipper<Rect> {
  _Below(this.t);
  final double t;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, size.height * t, size.width, size.height);

  @override
  bool shouldReclip(_Below old) => old.t != t;
}

class _RollerPainter extends CustomPainter {
  _RollerPainter(this.t, this.high, this.over, this.color, this.ink);
  final double t;
  final double high;
  final double over;
  final Color color;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    // Rolls on at the top edge and off at the bottom one.
    final there = (math.min(t, 1 - t) / 0.05).clamp(0.0, 1.0);
    if (there < 0.1) return;
    final h = high * there;
    final y = size.height * t;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(4, y - h / 2, size.width - 4, y + h / 2),
      Radius.circular(h * 0.22),
    );
    canvas
      ..drawRect(
        Rect.fromLTRB(over, y, size.width - over, y + h * 1.1),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x55000000), Color(0x00000000)],
          ).createShader(Rect.fromLTWH(0, y, 1, h * 1.1)),
      )
      ..drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.black, 0.35)!,
              Color.lerp(color, Colors.white, 0.42)!,
              color,
              Color.lerp(color, Colors.black, 0.5)!,
            ],
            stops: const [0, 0.28, 0.55, 1],
          ).createShader(body.outerRect),
      )
      ..save()
      ..clipRRect(body);
    // Ink marks travel over the surface as far as the roller has rolled.
    final turn = y / (high / 2);
    for (var i = 0; i < 9; i++) {
      final a = turn + i * math.pi * 2 / 9;
      if (math.cos(a) < 0) continue;
      final at = y + math.sin(a) * h / 2;
      final flat = math.cos(a) * h * 0.09 + 0.4;
      final from = size.width * (0.12 + 0.09 * (i % 4));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            from,
            at - flat,
            from + size.width * (0.24 + 0.1 * (i % 3)),
            at + flat,
          ),
          Radius.circular(flat),
        ),
        Paint()..color = ink.withValues(alpha: 0.75),
      );
    }
    canvas.restore();
    // Axle ends.
    for (final x in [0.0, size.width - 8]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y - h * 0.2, 8, h * 0.4),
          const Radius.circular(3),
        ),
        Paint()..color = Color.lerp(color, Colors.white, 0.3)!,
      );
    }
  }

  @override
  bool shouldRepaint(_RollerPainter old) =>
      old.t != t || old.high != high || old.color != color || old.ink != ink;
}
