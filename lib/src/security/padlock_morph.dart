import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A padlock with weight: it snaps shut, springs open and rattles when refused.
///
/// Visual feedback only. Set [locked] from the real state of what it stands
/// for.
class PadlockMorph extends StatefulWidget {
  /// Creates a padlock.
  const PadlockMorph({
    super.key,
    required this.locked,
    this.refusals = 0,
    this.onTap,
    this.size = 150,
    this.lockedColor,
    this.unlockedColor = const Color(0xFF16875A),
    this.shackleColor = const Color(0xFF9AA3B2),
    this.duration = const Duration(milliseconds: 620),
    this.semanticLabel = 'Lock',
  });

  /// Whether it is locked.
  final bool locked;

  /// Raise this each time an attempt to open it is refused.
  final int refusals;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Height.
  final double size;

  /// Body colour when locked. Defaults to primary.
  final Color? lockedColor;

  /// Body colour when open.
  final Color unlockedColor;

  /// Metal colour.
  final Color shackleColor;

  /// Length of locking and unlocking.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<PadlockMorph> createState() => _PadlockMorphState();
}

class _PadlockMorphState extends State<PadlockMorph>
    with TickerProviderStateMixin {
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.locked ? 0 : 1,
  );
  late final AnimationController _rattle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(PadlockMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _open.duration = widget.duration;
    if (oldWidget.locked != widget.locked) {
      Motion.drive(context, _open, widget.locked ? 0 : 1);
    }
    if (widget.refusals > oldWidget.refusals) Motion.play(context, _rattle);
  }

  @override
  void dispose() {
    _open.dispose();
    _rattle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.lockedColor ?? Theme.of(context).colorScheme.primary;
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      value: widget.locked ? 'Locked' : 'Unlocked',
      liveRegion: true,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: CustomPaint(
          size: Size(
            math.max(44, widget.size * 0.86),
            math.max(44, widget.size),
          ),
          painter: _LockPainter(
            _open,
            _rattle,
            color,
            widget.unlockedColor,
            widget.shackleColor,
          ),
        ),
      ),
    );
  }
}

class _LockPainter extends CustomPainter {
  _LockPainter(this.open, this.rattle, this.shut, this.free, this.metal)
    : super(repaint: Listenable.merge([open, rattle]));

  final Animation<double> open;
  final Animation<double> rattle;
  final Color shut;
  final Color free;
  final Color metal;

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width / 0.86, size.height);
    final t = open.value;
    final closing = open.status == AnimationStatus.reverse;
    // Opening: the bolt frees, the shackle jumps, then swings round. Closing
    // runs the same way back but lands with a knock.
    final lift = closing
        ? Curves.easeIn.transform((t / 0.55).clamp(0.0, 1.0))
        : const Interval(
            0.1,
            0.7,
            curve: SpringCurve(damping: 0.4),
          ).transform(t);
    final swing = const Interval(
      0.45,
      1,
      curve: Curves.easeInOutCubic,
    ).transform(t);
    final knock = closing && t < 0.3 ? math.sin(t / 0.3 * math.pi) * 0.05 : 0.0;
    final shake = rattle.isAnimating
        ? math.sin(rattle.value * math.pi * 8) * (1 - rattle.value)
        : 0.0;
    final color = Color.lerp(
      shut,
      free,
      const Interval(0.2, 0.6).transform(t),
    )!;

    canvas
      ..translate(size.width / 2, size.height)
      ..rotate(shake * 0.09)
      ..scale(1 + knock * 0.7, 1 - knock);
    final body = Rect.fromLTRB(-u * 0.4, -u * 0.58, u * 0.4, -u * 0.02);
    final rise =
        u * 0.13 * lift + (rattle.isAnimating ? shake.abs() * u * 0.025 : 0);

    // Shackle: turns about its right leg, narrowing as it comes round.
    final half = u * 0.23;
    final face = math.cos(swing * math.pi);
    final right = half;
    final left = right - half * 2 * face;
    final top = body.top - u * 0.16 - rise;
    final leg = body.top + u * 0.16 - rise;
    final mid = (left + right) / 2;
    final shackle = Path()
      ..moveTo(right, body.top + u * 0.16)
      ..lineTo(right, top)
      ..arcTo(
        Rect.fromCenter(
          center: Offset(mid, top),
          width: math.max(1, (right - left).abs()),
          height: half * 2,
        ),
        face >= 0 ? 0 : math.pi,
        face >= 0 ? -math.pi : math.pi,
        false,
      )
      ..lineTo(left, leg);
    Paint pen(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    canvas
      ..drawPath(
        shackle,
        pen(Color.lerp(metal, Colors.black, 0.22)!, u * 0.115),
      )
      ..drawPath(
        shackle.shift(Offset(-u * 0.012, 0)),
        pen(Color.lerp(metal, Colors.white, 0.25)!, u * 0.05),
      );

    final block = RRect.fromRectAndRadius(body, Radius.circular(u * 0.13));
    canvas
      ..drawRRect(
        block.shift(Offset(0, u * 0.02)),
        Paint()..color = Color.lerp(color, Colors.black, 0.28)!,
      )
      ..drawRRect(block, Paint()..color = color);

    // The keyhole turns a quarter as the bolt slides.
    final key = const Interval(0, 0.4, curve: Curves.easeInOut).transform(t);
    canvas
      ..translate(0, -u * 0.31)
      ..rotate(key * math.pi / 2);
    final hole = Paint()..color = Colors.white;
    canvas
      ..drawCircle(Offset(0, -u * 0.035), u * 0.062, hole)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-u * 0.027, -u * 0.03, u * 0.027, u * 0.115),
          Radius.circular(u * 0.027),
        ),
        hole,
      );
  }

  @override
  bool shouldRepaint(_LockPainter old) =>
      old.shut != shut || old.free != free || old.metal != metal;
}
