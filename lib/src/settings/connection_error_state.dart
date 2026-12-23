import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Error illustration: a plug that has come out of its socket.
///
/// While [retrying], the plug pushes back in and current runs down the cable.
/// If the retry fails it is thrown out again.
class ConnectionErrorState extends StatefulWidget {
  /// Creates a connection error.
  const ConnectionErrorState({
    super.key,
    required this.retrying,
    required this.onRetry,
    this.title = 'You are offline',
    this.message = 'Check your connection and try again.',
    this.retryLabel = 'Try again',
    this.retryingLabel = 'Reconnecting',
    this.color,
    this.illustrationWidth = 260,
  });

  /// Whether a retry is in progress.
  final bool retrying;

  /// Called when the button is pressed.
  final VoidCallback onRetry;

  /// Headline.
  final String title;

  /// What went wrong and what to do.
  final String message;

  /// Button label.
  final String retryLabel;

  /// Button label while [retrying].
  final String retryingLabel;

  /// Cable colour. Defaults to primary.
  final Color? color;

  /// Illustration width.
  final double illustrationWidth;

  @override
  State<ConnectionErrorState> createState() => _ConnectionErrorStateState();
}

class _ConnectionErrorStateState extends State<ConnectionErrorState>
    with TickerProviderStateMixin {
  late final AnimationController _plug = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 760),
    value: widget.retrying ? 1 : 0,
  );
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.loop(context, _idle);
  }

  @override
  void didUpdateWidget(ConnectionErrorState oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.retrying == widget.retrying) return;
    if (Motion.reduced(context)) {
      _plug.value = widget.retrying ? 1 : 0;
    } else {
      widget.retrying ? _plug.forward() : _plug.reverse();
    }
  }

  @override
  void dispose() {
    _plug.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, const Duration(milliseconds: 240));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(
                widget.illustrationWidth,
                widget.illustrationWidth * 0.42,
              ),
              painter: _PlugPainter(
                _plug,
                _idle,
                widget.color ?? scheme.primary,
                scheme.onSurface,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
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
        const SizedBox(height: 6),
        Text(
          widget.message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: widget.retrying ? null : widget.onRetry,
          style: FilledButton.styleFrom(minimumSize: const Size(148, 48)),
          child: AnimatedSwitcher(
            duration: time,
            child: Text(
              widget.retrying ? widget.retryingLabel : widget.retryLabel,
              key: ValueKey(widget.retrying),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlugPainter extends CustomPainter {
  _PlugPainter(this.plug, this.idle, this.cable, this.ink)
    : super(repaint: Listenable.merge([plug, idle]));

  final AnimationController plug;
  final Animation<double> idle;
  final Color cable;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final y = h * 0.52;
    final leaving = plug.status == AnimationStatus.reverse;
    final joined = leaving
        ? 1 - const SpringCurve(damping: 0.42).transform(1 - plug.value)
        : Curves.easeInBack.transform(plug.value);
    final bob = math.sin(idle.value * math.pi * 2) * h * 0.02;
    final gap = w * 0.16 * (1 - joined);
    final live = plug.value == 1;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.075
      ..strokeCap = StrokeCap.round
      ..color = cable;
    final body = Paint()..color = ink;
    final rightX = w / 2 + gap / 2;
    final leftX = w / 2 - gap / 2;
    final loose = 1 - joined.clamp(0.0, 1.0);

    // The plug sags and tilts while loose and straightens as it goes home.
    final plugY = y + (h * 0.05 + bob) * loose;
    final path = Path()
      ..moveTo(0, h * 0.82)
      ..cubicTo(w * 0.12, h * 0.95, w * 0.14, plugY, leftX - h * 0.42, plugY);
    canvas.drawPath(path, line);
    canvas
      ..save()
      ..translate(leftX, plugY)
      ..rotate(0.09 * loose);
    final prong = Paint()
      ..color = Color.lerp(ink, const Color(0xFF9AA3B5), 0.6)!
      ..strokeWidth = h * 0.06
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(-h * 0.05, -h * 0.1), Offset(h * 0.14, -h * 0.1), prong)
      ..drawLine(Offset(-h * 0.05, h * 0.1), Offset(h * 0.14, h * 0.1), prong)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(-h * 0.42, -h * 0.2, -h * 0.02, h * 0.2),
          topLeft: Radius.circular(h * 0.16),
          bottomLeft: Radius.circular(h * 0.16),
          topRight: Radius.circular(h * 0.05),
          bottomRight: Radius.circular(h * 0.05),
        ),
        body,
      )
      ..restore();

    final socket = Path()
      ..moveTo(rightX + h * 0.42, y)
      ..cubicTo(w * 0.86, y, w * 0.88, h * 0.1, w, h * 0.2);
    canvas
      ..drawPath(socket, line)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            rightX + h * 0.02,
            -h * 0.23 + y,
            rightX + h * 0.44,
            h * 0.23 + y,
          ),
          topLeft: Radius.circular(h * 0.05),
          bottomLeft: Radius.circular(h * 0.05),
          topRight: Radius.circular(h * 0.18),
          bottomRight: Radius.circular(h * 0.18),
        ),
        body,
      );

    if (live) {
      for (final (cablePath, offset) in [(path, 0.0), (socket, 0.5)]) {
        final metric = cablePath.computeMetrics().first;
        final p = (idle.value * 2 + offset) % 1;
        final at = metric.getTangentForOffset(metric.length * p);
        if (at != null) {
          canvas.drawCircle(
            at.position,
            h * 0.028,
            Paint()..color = Colors.white,
          );
        }
      }
    } else if (joined < 0.4) {
      // Sparks jump from the prongs once per idle cycle.
      final s = const Interval(0.1, 0.4).transform(idle.value);
      if (s > 0 && s < 1) {
        final spark = Paint()
          ..color = const Color(0xFFF0A020).withValues(alpha: 1 - s)
          ..strokeWidth = h * 0.032
          ..strokeCap = StrokeCap.round;
        for (final a in const [-0.9, 0.0, 0.9]) {
          final dir = Offset.fromDirection(a);
          final from = Offset(leftX + h * 0.2, plugY);
          canvas.drawLine(
            from + dir * h * (0.05 + 0.1 * s),
            from + dir * h * (0.1 + 0.16 * math.sqrt(s)),
            spark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PlugPainter old) => old.cable != cable || old.ink != ink;
}
