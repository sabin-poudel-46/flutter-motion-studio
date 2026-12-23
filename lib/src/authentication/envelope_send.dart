import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Folds a form into an envelope, posts it, and reveals a confirmation.
///
/// Built for "forgot password" and "magic link" screens, where the thing the
/// user is waiting for really is an email.
class EnvelopeSend extends StatefulWidget {
  /// Creates the send transition.
  const EnvelopeSend({
    super.key,
    required this.sent,
    required this.form,
    required this.confirmation,
    this.duration = const Duration(milliseconds: 2100),
    this.envelopeSize = const Size(132, 92),
    this.envelopeColor,
    this.flapColor,
    this.onDelivered,
  });

  /// Flip to true to post the form, false to bring it back.
  final bool sent;

  /// Content before sending. It is what folds into the envelope.
  final Widget form;

  /// Content after the envelope has left.
  final Widget confirmation;

  /// Length of the whole sequence.
  final Duration duration;

  /// Size of the envelope at rest.
  final Size envelopeSize;

  /// Envelope body colour. Defaults to primary.
  final Color? envelopeColor;

  /// Flap colour. Defaults to a darker body colour.
  final Color? flapColor;

  /// Called when the confirmation is fully visible.
  final VoidCallback? onDelivered;

  @override
  State<EnvelopeSend> createState() => _EnvelopeSendState();
}

class _EnvelopeSendState extends State<EnvelopeSend>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.3,
        value: widget.sent ? 1 : 0,
      )..addStatusListener((status) {
        if (status.isCompleted) Motion.report(widget.onDelivered);
      });

  @override
  void didUpdateWidget(EnvelopeSend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sent == widget.sent) return;
    if (Motion.reduced(context)) {
      _controller.value = widget.sent ? 1 : 0;
    } else {
      widget.sent ? _controller.forward() : _controller.reverse();
    }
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
    final body = widget.envelopeColor ?? Theme.of(context).colorScheme.primary;
    final flap =
        widget.flapColor ?? Color.lerp(body, const Color(0xFF000000), 0.22)!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final returning = _controller.status == AnimationStatus.reverse;
        final fold = _at(0, 0.24, MotionCurves.move);
        final appear = _at(0.14, 0.28, MotionCurves.enter);
        final close = _at(0.28, 0.42, Curves.easeInOut);
        final crouch = _at(0.42, 0.54, Curves.easeOut);
        final fly = _at(0.54, 0.8, Curves.easeInCubic);
        final arrive = _at(0.74, 1, MotionCurves.enter);
        final travel = Offset(
          -10 * crouch + 260 * fly,
          14 * crouch - 230 * math.pow(fly, 1.5),
        );
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: (1 - _at(0.1, 0.22)).clamp(0, 1),
              child: Transform.scale(
                scaleX: 1 - 0.62 * fold,
                scaleY: 1 - 0.72 * fold,
                child: IgnorePointer(
                  ignoring: widget.sent,
                  child: ExcludeSemantics(
                    excluding: widget.sent,
                    child: ExcludeFocus(
                      excluding: widget.sent,
                      child: widget.form,
                    ),
                  ),
                ),
              ),
            ),
            if (appear > 0 && fly < 1 && !returning)
              Transform.translate(
                offset: travel,
                child: Transform.rotate(
                  angle: -0.1 * crouch + 0.02 - 0.42 * fly,
                  child: Transform.scale(
                    scale: (0.7 + 0.3 * appear) * (1 - 0.45 * fly),
                    child: Opacity(
                      opacity: appear * (1 - _at(0.72, 0.8)),
                      child: CustomPaint(
                        size: widget.envelopeSize,
                        painter: _EnvelopePainter(close, body, flap),
                      ),
                    ),
                  ),
                ),
              ),
            if (arrive > 0)
              Opacity(
                opacity: arrive,
                child: Transform.translate(
                  offset: Offset(0, 24 * (1 - arrive)),
                  child: IgnorePointer(
                    ignoring: !widget.sent,
                    child: Semantics(
                      liveRegion: true,
                      child: widget.confirmation,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EnvelopePainter extends CustomPainter {
  _EnvelopePainter(this.close, this.body, this.flap);

  final double close;
  final Color body;
  final Color flap;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(9),
    );
    // Flap angle: up while open, folded over the front when closed.
    final tip = h * (-0.52 + 1.12 * close);
    final flapPath = Path()
      ..moveTo(3, 3)
      ..lineTo(w / 2 - 7, tip - 4 * tip.sign)
      ..quadraticBezierTo(w / 2, tip, w / 2 + 7, tip - 4 * tip.sign)
      ..lineTo(w - 3, 3)
      ..close();
    if (close < 0.5) canvas.drawPath(flapPath, Paint()..color = flap);

    canvas.drawRRect(rrect, Paint()..color = flap);
    // The letter slides down as the flap closes.
    final letter = Rect.fromLTWH(
      w * 0.1,
      -h * 0.28 * (1 - close) + 6,
      w * 0.8,
      h * 0.8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(letter, const Radius.circular(5)),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final ink = Paint()
      ..color = body.withValues(alpha: 0.35)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) {
      final y = letter.top + 13 + i * 11;
      canvas.drawLine(
        Offset(letter.left + 12, y),
        Offset(letter.left + (i == 0 ? 62 : 40), y),
        ink,
      );
    }
    final pocket = Path()
      ..moveTo(0, 7)
      ..lineTo(w / 2, h * 0.62)
      ..lineTo(w, 7)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas
      ..save()
      ..clipRRect(rrect)
      ..drawPath(pocket, Paint()..color = body)
      ..restore();
    if (close >= 0.5) {
      canvas
        ..drawShadow(flapPath, const Color(0xFF000000), 3, false)
        ..drawPath(flapPath, Paint()..color = Color.lerp(flap, body, 0.45)!);
    }
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) =>
      old.close != close || old.body != body || old.flap != flap;
}
