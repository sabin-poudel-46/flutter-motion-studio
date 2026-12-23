import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Empty-state illustration: an open box with nothing much inside.
class EmptyState extends StatefulWidget {
  /// Creates an empty state.
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.action,
    this.color = const Color(0xFFF0A95B),
    this.accentColor,
    this.illustrationSize = 170,
    this.period = const Duration(milliseconds: 3600),
  });

  /// Headline.
  final String title;

  /// Supporting text. Say what will fill this space.
  final String? message;

  /// Button that resolves the empty state.
  final Widget? action;

  /// Cardboard colour.
  final Color color;

  /// Colour of the drifting shapes. Defaults to primary.
  final Color? accentColor;

  /// Illustration width.
  final double illustrationSize;

  /// Length of one idle loop.
  final Duration period;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_enter.isDismissed) Motion.play(context, _enter);
    Motion.loop(context, _idle, rest: 0.3);
  }

  @override
  void dispose() {
    _enter.dispose();
    _idle.dispose();
    super.dispose();
  }

  Widget _rise(double begin, Widget child) {
    final animation = _enter.drive(
      CurveTween(
        curve: Interval(begin, begin + 0.5, curve: MotionCurves.enter),
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, 0.4), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(
                widget.illustrationSize,
                widget.illustrationSize * 0.95,
              ),
              painter: _BoxPainter(
                _enter,
                _idle,
                widget.color,
                widget.accentColor ?? scheme.primary,
                scheme.onSurface.withValues(alpha: 0.12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _rise(
          0.3,
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ),
        if (widget.message != null) ...[
          const SizedBox(height: 6),
          _rise(
            0.4,
            Text(
              widget.message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (widget.action != null) ...[
          const SizedBox(height: 18),
          _rise(0.5, widget.action!),
        ],
      ],
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.enter, this.idle, this.card, this.accent, this.shadow)
    : super(repaint: Listenable.merge([enter, idle]));

  final Animation<double> enter;
  final Animation<double> idle;
  final Color card;
  final Color accent;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width;
    final drop = const Interval(
      0,
      0.7,
      curve: SpringCurve(damping: 0.45),
    ).transform(enter.value);
    final open = const Interval(
      0.35,
      1,
      curve: SpringCurve(damping: 0.5),
    ).transform(enter.value);
    final phase = idle.value * math.pi * 2;
    final dark = Color.lerp(card, const Color(0xFF3A1F0A), 0.28)!;
    final light = Color.lerp(card, const Color(0xFFFFFFFF), 0.25)!;
    final base = size.height * 0.94;
    final left = u * 0.24;
    final right = u * 0.76;
    final top = size.height * 0.56;

    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(u / 2, base),
          width: u * 0.74 * drop.clamp(0, 1),
          height: u * 0.07,
        ),
        Paint()..color = shadow,
      )
      ..save()
      ..translate(0, -size.height * 0.5 * (1 - drop))
      ..drawRect(
        Rect.fromLTRB(left, top, right, top + u * 0.12),
        Paint()..color = dark,
      );

    // Shapes drift up and out of the box, thinning as they go.
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-u, -size.height, u * 2, top + u * 0.08));
    for (var i = 0; i < 3; i++) {
      final t = (idle.value + i / 3) % 1;
      final x =
          u * (0.5 + (i - 1) * 0.13) +
          math.sin(t * math.pi * 2 + i * 2) * u * 0.055;
      final y = top + u * 0.12 - t * size.height * 0.62;
      final alpha = (math.sin(t * math.pi) * 1.5 * open).clamp(0.0, 1.0);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.022
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = accent.withValues(alpha: alpha);
      final r = u * 0.045;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(math.sin(t * math.pi * 2) * 0.5 + i);
      switch (i) {
        case 0:
          canvas.drawCircle(Offset.zero, r, paint);
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCircle(center: Offset.zero, radius: r),
              Radius.circular(r * 0.35),
            ),
            paint,
          );
        default:
          canvas
            ..drawLine(Offset(-r, 0), Offset(r, 0), paint)
            ..drawLine(Offset(0, -r), Offset(0, r), paint);
      }
      canvas.restore();
    }
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(left, top + u * 0.05, right, base),
        bottomLeft: Radius.circular(u * 0.03),
        bottomRight: Radius.circular(u * 0.03),
      ),
      Paint()..color = card,
    );
    canvas.drawRect(
      Rect.fromLTRB(u * 0.46, top + u * 0.05, u * 0.54, top + u * 0.17),
      Paint()..color = dark.withValues(alpha: 0.5),
    );

    // Flaps breathe by a couple of degrees.
    final sway = math.sin(phase) * 0.06;
    void flap(double x, double direction) {
      final angle = direction * (0.1 + (0.62 + sway) * open);
      canvas
        ..save()
        ..translate(x, top + u * 0.05)
        ..rotate(angle);
      final w = u * 0.27 * direction;
      canvas
        ..drawPath(
          Path()
            ..moveTo(0, 0)
            ..lineTo(w, -u * 0.02)
            ..lineTo(w, u * 0.075)
            ..lineTo(0, u * 0.095)
            ..close(),
          Paint()..color = light,
        )
        ..restore();
    }

    flap(left, -1);
    flap(right, 1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoxPainter old) =>
      old.card != card || old.accent != accent || old.shadow != shadow;
}
