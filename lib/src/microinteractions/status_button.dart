import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Phase of a [StatusButton].
enum ButtonPhase {
  /// Shows the label and accepts taps.
  idle,

  /// Collapsed to a spinner.
  loading,

  /// Reopened with a tick.
  success,

  /// Reopened with a cross, after a shake.
  failure,
}

/// A button that becomes its own progress indicator and result.
class StatusButton extends StatefulWidget {
  /// Creates a status button.
  const StatusButton({
    super.key,
    required this.phase,
    required this.label,
    required this.onPressed,
    this.successLabel = 'Done',
    this.failureLabel = 'Try again',
    this.width = 240,
    this.height = 56,
    this.color,
    this.foregroundColor,
    this.successColor = const Color(0xFF1C9A62),
    this.failureColor,
    this.duration = const Duration(milliseconds: 460),
  });

  /// Current phase.
  final ButtonPhase phase;

  /// Label while idle.
  final String label;

  /// Called when tapped in the idle or failure phase.
  final VoidCallback? onPressed;

  /// Label on success.
  final String successLabel;

  /// Label on failure.
  final String failureLabel;

  /// Width while open. Limited to the space available.
  final double width;

  /// Height, and width while loading.
  final double height;

  /// Idle colour. Defaults to primary.
  final Color? color;

  /// Label colour. Defaults to on-primary.
  final Color? foregroundColor;

  /// Success colour.
  final Color successColor;

  /// Failure colour. Defaults to the theme's error colour.
  final Color? failureColor;

  /// Time to change phase.
  final Duration duration;

  @override
  State<StatusButton> createState() => _StatusButtonState();
}

class _StatusButtonState extends State<StatusButton>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  void _sync() {
    if (widget.phase == ButtonPhase.loading) {
      Motion.loop(context, _spin, rest: 0.2);
    } else {
      _spin.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StatusButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase == widget.phase) return;
    _sync();
    if (widget.phase == ButtonPhase.failure) Motion.play(context, _shake);
  }

  @override
  void dispose() {
    _spin.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final phase = widget.phase;
    final time = Motion.duration(context, widget.duration);
    final ink = widget.foregroundColor ?? scheme.onPrimary;
    final loading = phase == ButtonPhase.loading;
    final tappable =
        widget.onPressed != null &&
        (phase == ButtonPhase.idle || phase == ButtonPhase.failure);
    final (text, icon) = switch (phase) {
      ButtonPhase.idle || ButtonPhase.loading => (widget.label, null),
      ButtonPhase.success => (widget.successLabel, true),
      ButtonPhase.failure => (widget.failureLabel, false),
    };
    final color = switch (phase) {
      ButtonPhase.success => widget.successColor,
      ButtonPhase.failure => widget.failureColor ?? scheme.error,
      _ => widget.color ?? scheme.primary,
    };
    final onColor = phase == ButtonPhase.idle || loading ? ink : Colors.white;

    return Semantics(
      button: true,
      liveRegion: true,
      enabled: tappable,
      label: loading ? 'Loading' : text,
      excludeSemantics: true,
      onTap: tappable ? widget.onPressed : null,
      child: GestureDetector(
        onTap: tappable ? widget.onPressed : null,
        child: AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            final t = _shake.value;
            return Transform.translate(
              offset: Offset(
                math.sin(t * math.pi * 6) * math.pow(1 - t, 1.6) * 11,
                0,
              ),
              child: child,
            );
          },
          child: AnimatedContainer(
            duration: time,
            curve: loading
                ? MotionCurves.move
                : const SpringCurve(damping: 0.68),
            width: loading ? widget.height : widget.width,
            height: widget.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedOpacity(
                  duration: time * 0.6,
                  opacity: loading ? 1 : 0,
                  child: CustomPaint(
                    size: Size.square(widget.height * 0.44),
                    painter: _SpinnerPainter(_spin, ink),
                  ),
                ),
                AnimatedSwitcher(
                  duration: time,
                  switchInCurve: const Interval(0.35, 1, curve: Curves.easeOut),
                  switchOutCurve: const Interval(0.6, 1),
                  child: loading
                      ? const SizedBox(key: ValueKey('loading'))
                      : OverflowBox(
                          key: ValueKey(phase),
                          maxWidth: widget.width,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (icon != null) ...[
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: time * 1.6,
                                  curve: const Interval(
                                    0.3,
                                    1,
                                    curve: Curves.easeOutCubic,
                                  ),
                                  builder: (context, t, _) => CustomPaint(
                                    size: const Size.square(20),
                                    painter: _MarkPainter(t, icon, onColor),
                                  ),
                                ),
                                const SizedBox(width: 9),
                              ],
                              Flexible(
                                child: Text(
                                  text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: onColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter(this.spin, this.color) : super(repaint: spin);

  final Animation<double> spin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = spin.value;
    canvas.drawArc(
      (Offset.zero & size).deflate(1.5),
      t * math.pi * 4,
      math.pi * (0.5 + 0.8 * (0.5 - 0.5 * math.cos(t * math.pi * 2))),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.color != color;
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, this.tick, this.color);

  final double t;
  final bool tick;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final u = size.shortestSide;
    final path = Path();
    if (tick) {
      path
        ..moveTo(u * 0.14, u * 0.54)
        ..lineTo(u * 0.4, u * 0.78)
        ..lineTo(u * 0.88, u * 0.24);
    } else {
      path
        ..moveTo(u * 0.2, u * 0.2)
        ..lineTo(u * 0.8, u * 0.8)
        ..moveTo(u * 0.8, u * 0.2)
        ..lineTo(u * 0.2, u * 0.8);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t || old.color != color;
}
