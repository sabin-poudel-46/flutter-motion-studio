import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Result shown by [ValidationFeedback].
enum ValidationStatus {
  /// Nothing to report.
  idle,

  /// The input was rejected.
  error,

  /// The input was accepted.
  success,
}

/// Wraps any input and reacts to its validation result.
///
/// Errors shake the child and slide a message out from under it; success
/// settles a coloured outline and a check.
class ValidationFeedback extends StatefulWidget {
  /// Creates validation feedback around [child].
  const ValidationFeedback({
    super.key,
    required this.status,
    required this.child,
    this.message,
    this.attempt = 0,
    this.shakeDuration = const Duration(milliseconds: 520),
    this.shakeAmplitude = 10,
    this.shakeCount = 3,
    this.errorColor,
    this.successColor = const Color(0xFF1C9A62),
    this.radius = 14,
  });

  /// Current validation result.
  final ValidationStatus status;

  /// The input being validated.
  final Widget child;

  /// Text shown beneath the input for error and success.
  final String? message;

  /// Increment on each submit so repeated identical errors shake again.
  final int attempt;

  /// Length of the shake.
  final Duration shakeDuration;

  /// Peak horizontal displacement in logical pixels.
  final double shakeAmplitude;

  /// Number of full oscillations.
  final int shakeCount;

  /// Defaults to the theme's error colour.
  final Color? errorColor;

  /// Colour used for accepted input.
  final Color successColor;

  /// Corner radius of the outline. Match it to the child.
  final double radius;

  @override
  State<ValidationFeedback> createState() => _ValidationFeedbackState();
}

class _ValidationFeedbackState extends State<ValidationFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: widget.shakeDuration,
  );

  @override
  void didUpdateWidget(ValidationFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    _shake.duration = widget.shakeDuration;
    final failedAgain =
        oldWidget.status != widget.status ||
        oldWidget.attempt != widget.attempt;
    if (widget.status == ValidationStatus.error && failedAgain) {
      Motion.play(context, _shake);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  double get _dx {
    final t = _shake.value;
    return math.sin(t * math.pi * 2 * widget.shakeCount) *
        math.pow(1 - t, 1.6) *
        widget.shakeAmplitude;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, const Duration(milliseconds: 320));
    final color = switch (widget.status) {
      ValidationStatus.idle => Colors.transparent,
      ValidationStatus.error => widget.errorColor ?? scheme.error,
      ValidationStatus.success => widget.successColor,
    };
    final showMessage =
        widget.message != null && widget.status != ValidationStatus.idle;

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) =>
          Transform.translate(offset: Offset(_dx, 0), child: child),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: time,
            curve: MotionCurves.enter,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(color: color, width: 2),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              // A ring outside the field, so translucent fields stay clean.
              border: Border.all(
                color: color.withValues(alpha: color.a * 0.18),
                width: 4,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: widget.child,
          ),
          MotionSize(
            duration: time,
            curve: MotionCurves.enter,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: time,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: animation.drive(
                    Tween(
                      begin: const Offset(0, -0.5),
                      end: Offset.zero,
                    ).chain(CurveTween(curve: MotionCurves.enter)),
                  ),
                  child: child,
                ),
              ),
              child: showMessage
                  ? Semantics(
                      key: ValueKey(widget.message),
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                        child: Row(
                          children: [
                            Icon(
                              widget.status == ValidationStatus.error
                                  ? Icons.error_rounded
                                  : Icons.check_circle_rounded,
                              size: 17,
                              color: color,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                widget.message!,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}
