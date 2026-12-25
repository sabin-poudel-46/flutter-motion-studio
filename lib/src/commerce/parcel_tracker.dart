import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Order progress with a parcel that hops from stage to stage.
class ParcelTracker extends StatelessWidget {
  /// Creates a tracker.
  const ParcelTracker({
    super.key,
    required this.stages,
    required this.current,
    this.color,
    this.trackColor,
    this.parcelColor = const Color(0xFFD9A066),
    this.parcelSize = 34,
    this.hopHeight = 26,
    this.duration = const Duration(milliseconds: 900),
    this.curve = Curves.easeInOutCubic,
  });

  /// Names of the stages, in order.
  final List<String> stages;

  /// Index of the stage reached.
  final int current;

  /// Colour of completed stages. Defaults to primary.
  final Color? color;

  /// Colour of what is still ahead.
  final Color? trackColor;

  /// Cardboard colour.
  final Color parcelColor;

  /// Side of the parcel.
  final double parcelSize;

  /// How high the parcel jumps between stages.
  final double hopHeight;

  /// Time per stage. Skipping ahead takes proportionally longer, up to double.
  final Duration duration;

  /// Easing of the journey.
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    assert(stages.length > 1, 'A journey needs at least two stages');
    final scheme = Theme.of(context).colorScheme;
    final target = current.clamp(0, stages.length - 1);
    return Semantics(
      label: stages[target],
      value: '${target + 1} of ${stages.length}',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: target.toDouble()),
        duration: Motion.duration(context, duration),
        curve: curve,
        builder: (context, at, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomPaint(
              size: Size.fromHeight(parcelSize + hopHeight + 20),
              painter: _JourneyPainter(
                at: at,
                count: stages.length,
                color: color ?? scheme.primary,
                onColor: scheme.onPrimary,
                track: trackColor ?? scheme.onSurface.withValues(alpha: 0.12),
                parcel: parcelColor,
                side: parcelSize,
                hop: hopHeight,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, stage) in stages.indexed)
                  Expanded(
                    child: Text(
                      stage,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: Color.lerp(
                          scheme.onSurfaceVariant,
                          scheme.onSurface,
                          (1 - (at - i).abs()).clamp(0, 1),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyPainter extends CustomPainter {
  _JourneyPainter({
    required this.at,
    required this.count,
    required this.color,
    required this.onColor,
    required this.track,
    required this.parcel,
    required this.side,
    required this.hop,
  });

  final double at;
  final int count;
  final Color color;
  final Color onColor;
  final Color track;
  final Color parcel;
  final double side;
  final double hop;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 9;
    // Nodes sit above the centre of each label column.
    double x(double stage) => size.width * (stage + 0.5) / count;
    final line = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(x(0), y), Offset(x(count - 1), y), line..color = track)
      ..drawLine(Offset(x(0), y), Offset(x(at), y), line..color = color);
    for (var i = 0; i < count; i++) {
      final reached = (at - i + 0.25).clamp(0.0, 0.25) * 4;
      final pop = 1 + 0.35 * math.sin(reached * math.pi);
      final c = Offset(x(i.toDouble()), y);
      canvas.drawCircle(
        c,
        8 * pop,
        Paint()..color = Color.alphaBlend(track, onColor),
      );
      if (reached <= 0) continue;
      canvas.drawCircle(c, 8 * pop * reached, Paint()..color = color);
      final tick = Path()
        ..moveTo(c.dx - 3.2, c.dy + 0.2)
        ..lineTo(c.dx - 0.8, c.dy + 2.6)
        ..lineTo(c.dx + 3.4, c.dy - 2.4);
      canvas.drawPath(
        tick,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = onColor.withValues(alpha: reached),
      );
    }

    final leg = at - at.floorToDouble();
    final air = math.sin(leg * math.pi);
    final ground = y - 13;
    // Shadow shrinks as the parcel leaves the ground.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x(at), ground + 1),
        width: side * (0.9 - 0.35 * air),
        height: 5 - 2 * air,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.16 * (1 - 0.6 * air)),
    );
    // Crouches before the jump and again on landing.
    final squash = 0.12 * math.sin(leg * math.pi * 2).abs() * (1 - air);
    canvas
      ..save()
      ..translate(x(at), ground - hop * air)
      ..rotate(0.22 * math.sin(leg * math.pi * 2))
      ..scale(1 + squash, 1 - squash);
    final box = Rect.fromLTWH(-side / 2, -side, side, side);
    final r = Radius.circular(side * 0.12);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(box, r), Paint()..color = parcel)
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(box, r))
      // Lid, a shade lighter, and the tape across both.
      ..drawRect(
        Rect.fromLTWH(box.left, box.top, side, side * 0.3),
        Paint()..color = Color.lerp(parcel, Colors.white, 0.22)!,
      )
      ..drawRect(
        Rect.fromCenter(
          center: Offset(0, -side / 2),
          width: side * 0.2,
          height: side,
        ),
        Paint()..color = Color.lerp(parcel, Colors.white, 0.55)!,
      )
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_JourneyPainter old) => true;
}
