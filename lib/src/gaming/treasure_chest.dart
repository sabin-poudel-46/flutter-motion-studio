import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A chest that strains at its lid, then bursts open and lifts out the reward.
class TreasureChest extends StatefulWidget {
  /// Creates a chest.
  const TreasureChest({
    super.key,
    required this.open,
    required this.reward,
    this.onTap,
    this.onOpened,
    this.width = 210,
    this.woodColor = const Color(0xFF9A5A2E),
    this.metalColor = const Color(0xFFF4C04E),
    this.lightColor = const Color(0xFFFFE9A3),
    this.duration = const Duration(milliseconds: 1500),
    this.semanticLabel = 'Treasure chest',
  });

  /// Whether the chest is open.
  final bool open;

  /// What rises out of it.
  final Widget reward;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Called when the reward is on show.
  final VoidCallback? onOpened;

  /// Chest width. The reward needs about as much room again above it.
  final double width;

  /// Wood colour.
  final Color woodColor;

  /// Colour of bands and lock.
  final Color metalColor;

  /// Colour of the light inside.
  final Color lightColor;

  /// Length of the opening.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<TreasureChest> createState() => _TreasureChestState();
}

class _TreasureChestState extends State<TreasureChest>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.35,
        value: widget.open ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) Motion.report(widget.onOpened);
      });

  @override
  void didUpdateWidget(TreasureChest oldWidget) {
    super.didUpdateWidget(oldWidget);
    _open
      ..duration = widget.duration
      ..reverseDuration = widget.duration * 0.35;
    if (oldWidget.open != widget.open) {
      Motion.drive(context, _open, widget.open ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = w * 1.36;
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      value: widget.open ? 'Open' : 'Closed',
      excludeSemantics: !widget.open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _open,
          child: widget.reward,
          builder: (context, reward) {
            final t = _open.value;
            final strain = const Interval(0, 0.34).transform(t);
            final lid = const Interval(
              0.34,
              0.75,
              curve: SpringCurve(damping: 0.45),
            ).transform(t);
            final rise = const Interval(
              0.4,
              1,
              curve: SpringCurve(damping: 0.62),
            ).transform(t);
            final burst = const Interval(0.36, 0.95).transform(t);
            // Shakes harder the closer it gets to giving way.
            final jolt = strain < 1
                ? math.sin(strain * math.pi * 9) * strain * 0.035
                : 0.0;
            final squash = strain < 1 ? 0.05 * strain : 0.05 * (1 - lid);
            Widget layer(CustomPainter painter) => Positioned.fill(
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.identity()
                  ..rotateZ(jolt)
                  ..scaleByDouble(1 + squash, 1 - squash, 1, 1),
                child: CustomPaint(painter: painter),
              ),
            );
            return SizedBox(
              width: w,
              height: h,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  if (burst > 0)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _LightPainter(
                          burst,
                          lid.clamp(0, 1),
                          widget.lightColor,
                          widget.metalColor,
                        ),
                      ),
                    ),
                  layer(_ChestPainter(widget, lid, back: true)),
                  if (rise > 0)
                    Positioned(
                      bottom: w * (0.18 + 0.5 * rise),
                      child: Transform.scale(
                        scale: math.max(0, 0.2 + 0.8 * rise),
                        child: reward,
                      ),
                    ),
                  layer(_ChestPainter(widget, lid, back: false)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChestPainter extends CustomPainter {
  _ChestPainter(this.config, this.lid, {required this.back});
  final TreasureChest config;
  final double lid;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final base = Rect.fromLTRB(
      w * 0.08,
      size.height - w * 0.4,
      w * 0.92,
      size.height,
    );
    final wood = config.woodColor;
    final dark = Color.lerp(wood, Colors.black, 0.28)!;
    final deep = Color.lerp(wood, Colors.black, 0.62)!;
    final metal = Paint()..color = config.metalColor;
    final shade = Paint()
      ..color = Color.lerp(config.metalColor, Colors.black, 0.25)!;
    final hinge = base.top;
    const r = Radius.circular(10);

    if (back) {
      // Lid seen from outside when shut and from inside when thrown back.
      final open = lid.clamp(0.0, 1.3);
      final face = 1 - open * 1.1;
      final tall = w * 0.27;
      final height = tall * math.max(0.0, face);
      if (open > 0.02) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(
              base.left + 5,
              hinge - math.max(4, tall * math.min(1, open)),
              base.right - 5,
              hinge + 14,
            ),
            topLeft: const Radius.circular(26),
            topRight: const Radius.circular(26),
          ),
          Paint()..color = deep,
        );
      }
      if (face > 0) {
        final top = hinge - height - tall * 0.75 * math.min(1, open);
        final box = RRect.fromRectAndCorners(
          Rect.fromLTRB(base.left, top, base.right, top + height + 5),
          topLeft: Radius.elliptical(34, math.min(34, height)),
          topRight: Radius.elliptical(34, math.min(34, height)),
        );
        canvas.drawRRect(
          box,
          Paint()..color = Color.lerp(wood, Colors.white, 0.08)!,
        );
        for (final x in [0.2, 0.8]) {
          canvas.drawRect(
            Rect.fromLTWH(
              base.left + base.width * x - w * 0.035,
              top + 1,
              w * 0.07,
              height + 4,
            ),
            metal,
          );
        }
        canvas.drawRect(
          Rect.fromLTRB(
            base.left,
            top + height - 3,
            base.right,
            top + height + 5,
          ),
          shade,
        );
      }
      return;
    }

    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(base, bottomLeft: r, bottomRight: r),
        Paint()..color = wood,
      )
      ..drawRect(
        Rect.fromLTRB(
          base.left,
          base.top + base.height * 0.52,
          base.right,
          base.top + base.height * 0.56,
        ),
        Paint()..color = dark,
      );
    for (final x in [0.2, 0.8]) {
      canvas.drawRect(
        Rect.fromLTWH(
          base.left + base.width * x - w * 0.035,
          base.top,
          w * 0.07,
          base.height,
        ),
        metal,
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(base.left, base.top, base.right, base.top + 9),
      metal,
    );
    // The clasp drops away when the lid goes.
    final gone = lid.clamp(0.0, 1.0);
    final lock = Rect.fromCenter(
      center: Offset(w / 2, base.top + 10 + 7 * gone),
      width: w * 0.15,
      height: w * 0.16 * (1 - 0.25 * gone),
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(lock, const Radius.circular(6)),
        shade,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(lock.deflate(3), const Radius.circular(4)),
        metal,
      )
      ..drawCircle(lock.center - const Offset(0, 2), 4, Paint()..color = deep)
      ..drawRect(
        Rect.fromCenter(
          center: lock.center + const Offset(0, 4),
          width: 3.4,
          height: 9,
        ),
        Paint()..color = deep,
      );
  }

  @override
  bool shouldRepaint(_ChestPainter old) =>
      old.lid != lid || old.config != config;
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.t, this.open, this.color, this.coin);
  final double t;
  final double open;
  final Color color;
  final Color coin;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final from = Offset(w / 2, size.height - w * 0.36);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-w, -w, w * 2, size.height - w * 0.3));
    for (var i = 0; i < 7; i++) {
      final a = -math.pi / 2 + (i - 3) * 0.36 + 0.12 * (t - 0.5);
      final reach =
          w * (0.95 + 0.12 * (i % 2)) * Curves.easeOutCubic.transform(t);
      final beam = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(
          from.dx + math.cos(a - 0.09) * reach,
          from.dy + math.sin(a - 0.09) * reach,
        )
        ..lineTo(
          from.dx + math.cos(a + 0.09) * reach,
          from.dy + math.sin(a + 0.09) * reach,
        )
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.55 * open),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: from, radius: reach + 1)),
      );
    }
    canvas.restore();
    if (t >= 1) return;
    // Coins thrown up and out on real parabolas.
    for (var i = 0; i < 12; i++) {
      final side = (i / 11 - 0.5) * 2;
      final speed = 1.55 + 0.5 * math.sin(i * 2.7).abs();
      final x = from.dx + side * w * 0.72 * t;
      final y = from.dy - w * (speed * t - 1.75 * t * t);
      final spin = math.cos(t * 14 + i).abs();
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: 11 * math.max(0.25, spin),
          height: 11,
        ),
        Paint()
          ..color = coin.withValues(
            alpha: 1 - const Interval(0.7, 1).transform(t),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.t != t || old.open != open;
}
