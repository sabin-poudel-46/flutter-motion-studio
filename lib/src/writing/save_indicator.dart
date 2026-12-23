import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// What a [SaveIndicator] reports.
enum SaveState {
  /// Nothing to save.
  idle,

  /// Changes are on their way.
  saving,

  /// Everything is stored.
  saved,

  /// Kept on this device until there is a connection.
  offline,

  /// The last attempt failed.
  failed,
}

/// A quiet line that says where your words are. One ring carries every state,
/// so nothing blinks while you write.
class SaveIndicator extends StatefulWidget {
  /// Creates a save indicator.
  const SaveIndicator({
    super.key,
    required this.state,
    this.onRetry,
    this.labels = const {
      SaveState.idle: 'No changes',
      SaveState.saving: 'Saving…',
      SaveState.saved: 'Saved',
      SaveState.offline: 'Kept on this device',
      SaveState.failed: 'Couldn’t save',
    },
    this.retryLabel = 'Try again',
    this.color,
    this.savedColor = const Color(0xFF23845B),
    this.warningColor = const Color(0xFFB4621A),
    this.errorColor = const Color(0xFFC0392B),
    this.size = 20,
    this.textStyle,
  });

  /// Current state. Report [SaveState.saved] only when it is true.
  final SaveState state;

  /// Offered when saving failed or is waiting for a connection.
  final VoidCallback? onRetry;

  /// Text for each state.
  final Map<SaveState, String> labels;

  /// Label of the retry button.
  final String retryLabel;

  /// Colour while idle and saving.
  final Color? color;

  /// Colour when saved.
  final Color savedColor;

  /// Colour when offline.
  final Color warningColor;

  /// Colour after a failure.
  final Color errorColor;

  /// Size of the ring.
  final double size;

  /// Text style.
  final TextStyle? textStyle;

  @override
  State<SaveIndicator> createState() => _SaveIndicatorState();
}

class _SaveIndicatorState extends State<SaveIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  late SaveState _was = widget.state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _turn();
  }

  @override
  void didUpdateWidget(SaveIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state) return;
    _was = oldWidget.state;
    Motion.play(context, _change);
    _turn();
  }

  void _turn() {
    if (widget.state == SaveState.saving) {
      Motion.loop(context, _spin);
    } else if (_spin.isAnimating) {
      // Finishes the turn it is on, so the ring closes where it opened.
      _spin.animateTo(1, duration: const Duration(milliseconds: 240));
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _change.dispose();
    super.dispose();
  }

  Color _tint(SaveState s, ColorScheme scheme) => switch (s) {
    SaveState.idle ||
    SaveState.saving => widget.color ?? scheme.onSurfaceVariant,
    SaveState.saved => widget.savedColor,
    SaveState.offline => widget.warningColor,
    SaveState.failed => widget.errorColor,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = widget.labels[widget.state] ?? '';
    final quick = Motion.duration(context, const Duration(milliseconds: 260));
    final retry =
        widget.onRetry != null &&
        (widget.state == SaveState.failed || widget.state == SaveState.offline);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_spin, _change]),
              builder: (context, _) => CustomPaint(
                size: Size.square(widget.size),
                painter: _RingPainter(
                  from: _was,
                  to: widget.state,
                  t: _change.value,
                  spin: _spin.value,
                  color: Color.lerp(
                    _tint(_was, scheme),
                    _tint(widget.state, scheme),
                    _change.value,
                  )!,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Semantics(
            liveRegion: true,
            child: MotionSize(
              duration: quick,
              curve: MotionCurves.enter,
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: quick,
                layoutBuilder: (child, others) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Leaving labels must not hold the line at their width.
                    for (final o in others) Positioned(left: 0, child: o),
                    ?child,
                  ],
                ),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: a.drive(
                      Tween(begin: const Offset(0, 0.5), end: Offset.zero),
                    ),
                    child: child,
                  ),
                ),
                child: Text(
                  label,
                  key: ValueKey(label),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface,
                  ).merge(widget.textStyle),
                ),
              ),
            ),
          ),
        ),
        MotionSize(
          duration: quick,
          curve: MotionCurves.enter,
          alignment: Alignment.centerLeft,
          child: retry
              ? TextButton(
                  onPressed: widget.onRetry,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(widget.retryLabel, maxLines: 1, softWrap: false),
                )
              : const SizedBox(height: 48),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.from,
    required this.to,
    required this.t,
    required this.spin,
    required this.color,
  });

  final SaveState from;
  final SaveState to;
  final double t;
  final double spin;
  final Color color;

  static double _sweep(SaveState s) => switch (s) {
    SaveState.saving => 0.68,
    SaveState.idle => 1,
    _ => 1,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final wide = r * 0.2;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.translate(size.width / 2, size.height / 2);
    final ease = MotionCurves.enter.transform(t);
    final sweep = _sweep(from) + (_sweep(to) - _sweep(from)) * ease;
    // The ring breaks into dashes while the words wait on this device.
    final broken =
        (from == SaveState.offline ? 1 - ease : 0.0) +
        (to == SaveState.offline ? ease : 0.0);
    final box = Rect.fromCircle(center: Offset.zero, radius: r - wide / 2);
    final start = -math.pi / 2 + spin * math.pi * 2;
    const parts = 6;
    for (var i = 0; i < parts; i++) {
      final each = sweep * math.pi * 2 / parts;
      canvas.drawArc(
        box,
        start + i * each,
        each * (1 - 0.48 * broken.clamp(0, 1)),
        false,
        pen,
      );
    }
    _mark(
      canvas,
      pen,
      from,
      r,
      1 - Curves.easeOut.transform((t * 2.2).clamp(0, 1)),
    );
    _mark(
      canvas,
      pen,
      to,
      r,
      Curves.easeOutCubic.transform(((t - 0.3) / 0.7).clamp(0, 1)),
    );
  }

  void _mark(Canvas canvas, Paint pen, SaveState s, double r, double amount) {
    if (amount <= 0) return;
    switch (s) {
      case SaveState.saved:
        final path = Path()
          ..moveTo(-r * 0.4, r * 0.03)
          ..lineTo(-r * 0.1, r * 0.33)
          ..lineTo(r * 0.42, -r * 0.27);
        for (final m in path.computeMetrics()) {
          canvas.drawPath(m.extractPath(0, m.length * amount), pen);
        }
      case SaveState.failed:
        canvas
          ..drawLine(
            Offset(0, -r * 0.45),
            Offset(0, -r * 0.45 + r * 0.52 * amount),
            pen,
          )
          ..drawCircle(
            Offset(0, r * 0.44),
            r * 0.12 * amount,
            Paint()..color = pen.color,
          );
      case SaveState.offline:
        canvas.drawCircle(
          Offset.zero,
          r * 0.24 * amount,
          Paint()..color = pen.color,
        );
      case SaveState.idle || SaveState.saving:
        break;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}
