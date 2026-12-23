import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A voucher whose stub tears off along the perforation.
///
/// Drag the stub down to tear it by hand, or tap it. The tear follows the
/// finger, and the stub hangs back if it is not pulled far enough.
class CouponTear extends StatefulWidget {
  /// Creates a coupon.
  const CouponTear({
    super.key,
    required this.torn,
    required this.onTorn,
    required this.child,
    required this.stub,
    this.height = 116,
    this.stubWidth = 96,
    this.color,
    this.stubColor,
    this.radius = 18,
    this.tearDistance = 90,
    this.fallDuration = const Duration(milliseconds: 720),
    this.semanticLabel = 'Tear off coupon',
  });

  /// Whether the coupon has been used. Set back to false to restore the stub.
  final bool torn;

  /// Called once, when the stub comes loose.
  final VoidCallback onTorn;

  /// Content of the part that stays.
  final Widget child;

  /// Content of the part that tears off.
  final Widget stub;

  /// Coupon height.
  final double height;

  /// Width of the tear-off part.
  final double stubWidth;

  /// Paper colour. Defaults to surface.
  final Color? color;

  /// Stub colour. Defaults to primary.
  final Color? stubColor;

  /// Corner radius.
  final double radius;

  /// How far to pull before the paper gives.
  final double tearDistance;

  /// Time for the loose stub to fall away.
  final Duration fallDuration;

  /// Accessibility label of the stub.
  final String semanticLabel;

  @override
  State<CouponTear> createState() => _CouponTearState();
}

class _CouponTearState extends State<CouponTear> with TickerProviderStateMixin {
  // 0 is attached, 1 is the moment the last fibre gives.
  late final AnimationController _pull = AnimationController(
    vsync: this,
    value: widget.torn ? 1 : 0,
  );
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: widget.fallDuration,
    value: widget.torn ? 1 : 0,
  );

  @override
  void didUpdateWidget(CouponTear oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fall.duration = widget.fallDuration;
    if (oldWidget.torn == widget.torn) return;
    if (widget.torn) {
      if (_fall.isDismissed) _tear(notify: false);
    } else {
      _fall.value = 0;
      if (Motion.reduced(context)) {
        _pull.value = 0;
      } else {
        // A new stub slides back into place.
        _pull
          ..value = 0.55
          ..animateBack(
            0,
            duration: const Duration(milliseconds: 520),
            curve: MotionCurves.enter,
          );
      }
    }
  }

  Future<void> _tear({bool notify = true}) async {
    if (_fall.isAnimating || _fall.isCompleted) return;
    if (Motion.reduced(context)) {
      _pull.value = 1;
      _fall.value = 1;
      if (notify) widget.onTorn();
      return;
    }
    try {
      await _pull
          .animateTo(
            1,
            duration: Duration(
              milliseconds: (380 * (1 - _pull.value)).round() + 1,
            ),
            curve: Curves.easeIn,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    if (notify) widget.onTorn();
    await _fall.forward(from: 0);
  }

  void _drag(DragUpdateDetails d) {
    if (widget.torn || _fall.value > 0) return;
    final next = _pull.value + d.primaryDelta! / widget.tearDistance;
    _pull.value = next.clamp(0.0, 1.0);
    if (next >= 1) _tear();
  }

  void _release([DragEndDetails? d]) {
    if (widget.torn || _fall.value > 0 || _pull.isAnimating) return;
    if (Motion.reduced(context)) {
      _pull.value = 0;
    } else {
      _pull.animateBack(
        0,
        duration: const Duration(milliseconds: 420),
        curve: const SpringCurve(damping: 0.5),
      );
    }
  }

  @override
  void dispose() {
    _pull.dispose();
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paper = widget.color ?? scheme.surface;
    final ink = widget.stubColor ?? scheme.primary;
    return SizedBox(
      height: widget.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            right: widget.stubWidth,
            child: CustomPaint(
              painter: _PaperPainter(paper, widget.radius, stub: false),
              child: widget.child,
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: widget.stubWidth,
            child: AnimatedBuilder(
              animation: Listenable.merge([_pull, _fall]),
              child: Semantics(
                button: true,
                label: widget.semanticLabel,
                excludeSemantics: true,
                onTap: widget.torn ? null : _tear,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _tear,
                  onVerticalDragUpdate: _drag,
                  onVerticalDragEnd: _release,
                  onVerticalDragCancel: _release,
                  child: CustomPaint(
                    painter: _PaperPainter(ink, widget.radius, stub: true),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: scheme.onPrimary),
                      child: IconTheme.merge(
                        data: IconThemeData(color: scheme.onPrimary),
                        child: Center(child: widget.stub),
                      ),
                    ),
                  ),
                ),
              ),
              builder: (context, child) {
                final f = _fall.value;
                if (f >= 1) return const SizedBox();
                final pull = _pull.value;
                // Hinged at the bottom of the perforation while it tears, then
                // free to tumble.
                final angle = 0.3 * pull + 0.55 * f;
                final drop = 190 * f * f;
                return IgnorePointer(
                  ignoring: f > 0,
                  child: Opacity(
                    opacity: 1 - const Interval(0.35, 0.92).transform(f),
                    child: Transform.translate(
                      offset: Offset(10 * pull - 64 * f, 4 * pull + drop),
                      child: Transform.rotate(
                        angle: angle,
                        alignment: Alignment.bottomLeft,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Paper with rounded outer corners and a perforated inner edge.
class _PaperPainter extends CustomPainter {
  _PaperPainter(this.color, this.radius, {required this.stub});

  final Color color;
  final double radius;
  final bool stub;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(math.min(radius, size.shortestSide / 2));
    // Painted for the left part, mirrored for the stub.
    final path = Path()
      ..moveTo(r.x, 0)
      ..lineTo(size.width - 9, 0)
      ..arcToPoint(
        Offset(size.width, 9),
        radius: const Radius.circular(9),
        clockwise: false,
      );
    final span = size.height - 18;
    final holes = math.max(3, (span / 11).floor());
    final pitch = span / holes;
    for (var i = 0; i < holes; i++) {
      final y = 9 + pitch * i;
      path
        ..lineTo(size.width, y + pitch * 0.25)
        ..arcToPoint(
          Offset(size.width, y + pitch * 0.75),
          radius: Radius.circular(pitch * 0.25),
          clockwise: false,
        );
    }
    path
      ..lineTo(size.width, size.height - 9)
      ..arcToPoint(
        Offset(size.width - 9, size.height),
        radius: const Radius.circular(9),
        clockwise: false,
      )
      ..lineTo(r.x, size.height)
      ..arcToPoint(Offset(0, size.height - r.y), radius: r)
      ..lineTo(0, r.y)
      ..arcToPoint(Offset(r.x, 0), radius: r)
      ..close();
    if (stub) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.color != color || old.radius != radius || old.stub != stub;
}
