import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A card that is only an outline until the membership starts. Then colour
/// pours in from the corner and light runs over it once.
class MembershipCard extends StatelessWidget {
  /// Creates a membership card.
  const MembershipCard({
    super.key,
    required this.active,
    required this.title,
    required this.status,
    this.holder,
    this.color = const Color(0xFF4B2F8F),
    this.accentColor = const Color(0xFFF0B95B),
    this.width = 300,
    this.duration = const Duration(milliseconds: 1300),
    this.curve = MotionCurves.move,
    this.onActivated,
  });

  /// Whether the membership is running. Set it when this is confirmed.
  final bool active;

  /// Name of the membership.
  final String title;

  /// Short line such as a renewal date.
  final String status;

  /// Name on the card.
  final String? holder;

  /// Card colour.
  final Color color;

  /// Second colour, used for the arcs.
  final Color accentColor;

  /// Width. The height follows.
  final double width;

  /// Length of the change. Ending is quicker.
  final Duration duration;

  /// Easing of the colour that pours in.
  final Curve curve;

  /// Called when the card has filled.
  final VoidCallback? onActivated;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : const Color(0xFF17191F);
    return Semantics(
      container: true,
      label: [title, ?holder, status].join(', '),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: active ? 1 : 0),
        duration: Motion.duration(context, active ? duration : duration * 0.5),
        onEnd: () {
          if (active) Motion.report(onActivated);
        },
        builder: (context, t, _) {
          final pour = curve.transform((t / 0.72).clamp(0, 1));
          // Text turns light as the colour passes under it.
          Color ink(double from) => Color.lerp(
            scheme.onSurface,
            on,
            ((pour - from) / 0.25).clamp(0, 1),
          )!;
          return Transform.scale(
            scale: 1 + 0.025 * math.sin(t * math.pi),
            child: CustomPaint(
              painter: _CardPainter(
                pour,
                ((t - 0.5) / 0.5).clamp(0, 1),
                color,
                accentColor,
                scheme.onSurface.withValues(alpha: 0.35),
              ),
              child: SizedBox(
                width: width,
                height: width * 0.6,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: ink(0.62),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (holder != null)
                        Text(
                          holder!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: ink(0.2),
                          ),
                        ),
                      const SizedBox(height: 2),
                      AnimatedSwitcher(
                        duration: Motion.duration(
                          context,
                          const Duration(milliseconds: 300),
                        ),
                        layoutBuilder: (child, others) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...others, ?child],
                        ),
                        child: Text(
                          status,
                          key: ValueKey(status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: ink(0.12)),
                        ),
                      ),
                    ],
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

class _CardPainter extends CustomPainter {
  _CardPainter(this.pour, this.shine, this.color, this.accent, this.line);
  final double pour;
  final double shine;
  final Color color;
  final Color accent;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.06),
    );
    final far = Offset(size.width, size.height).distance;
    if (pour < 1) {
      final outline = Path()..addRRect(card.deflate(1));
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = line;
      for (final m in outline.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 11) {
          canvas.drawPath(m.extractPath(d, d + 5), pen);
        }
      }
    }
    if (pour <= 0) return;
    canvas
      ..save()
      ..clipRRect(card);
    final corner = Offset(0, size.height);
    // A front that is not quite round, like something poured.
    final front = Path()..moveTo(corner.dx, corner.dy);
    for (var i = 0; i <= 24; i++) {
      final a = -math.pi / 2 * i / 24;
      final r =
          far *
          1.12 *
          pour *
          (1 + 0.07 * math.sin(a * 7 + pour * 6) * (1 - pour));
      front.lineTo(corner.dx + math.cos(a) * r, corner.dy + math.sin(a) * r);
    }
    canvas
      ..clipPath(front..close())
      ..drawRect(Offset.zero & size, Paint()..color = color);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.035;
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(size.width * 0.96, size.height * 0.98),
        size.width * (0.13 + 0.085 * i),
        ring..color = accent.withValues(alpha: 0.95 - i * 0.23),
      );
    }
    if (shine > 0 && shine < 1) {
      final x = size.width * (-0.5 + 2 * shine);
      final band = Rect.fromLTWH(x, 0, size.width * 0.4, size.height);
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-1, -0.3),
            end: const Alignment(1, 0.3),
            colors: const [
              Color(0x00FFFFFF),
              Color(0x59FFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(band),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.pour != pour ||
      old.shine != shine ||
      old.color != color ||
      old.accent != accent ||
      old.line != line;
}
