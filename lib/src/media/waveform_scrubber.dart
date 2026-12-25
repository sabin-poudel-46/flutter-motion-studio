import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A recording you can see and drag through.
///
/// Bars swell around the finger, so you can pick a quiet gap or a loud moment
/// even though a fingertip covers a dozen of them.
class WaveformScrubber extends StatefulWidget {
  /// Creates a scrubber.
  const WaveformScrubber({
    super.key,
    required this.samples,
    required this.position,
    required this.onSeek,
    this.onSeekEnd,
    this.height = 88,
    this.barWidth = 4,
    this.gap = 3,
    this.color,
    this.playedColor,
    this.swell = 0.7,
    this.reach = 34,
    this.semanticLabel = 'Playback position',
  });

  /// Loudness over time, each from 0 to 1. Resampled to fit the width.
  final List<double> samples;

  /// Playback position from 0 to 1.
  final double position;

  /// Called continuously while dragging, and on tap.
  final ValueChanged<double> onSeek;

  /// Called when the finger lifts.
  final VoidCallback? onSeekEnd;

  /// Total height.
  final double height;

  /// Bar thickness.
  final double barWidth;

  /// Space between bars.
  final double gap;

  /// Colour of what is still to come.
  final Color? color;

  /// Colour of what has played. Defaults to primary.
  final Color? playedColor;

  /// How much bars grow under the finger.
  final double swell;

  /// How far to each side the swelling reaches.
  final double reach;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<WaveformScrubber> createState() => _WaveformScrubberState();
}

class _WaveformScrubberState extends State<WaveformScrubber> {
  bool _touching = false;
  double _x = 0;

  void _seek(double x) {
    final width = context.size?.width ?? 1;
    setState(() => _x = x.clamp(0.0, width));
    widget.onSeek((x / math.max(1, width)).clamp(0.0, 1.0));
  }

  void _end() {
    setState(() => _touching = false);
    widget.onSeekEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    void nudge(double by) =>
        widget.onSeek((widget.position + by).clamp(0.0, 1.0));
    String percent(double v) => '${(v.clamp(0, 1) * 100).round()}%';
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: percent(widget.position),
      increasedValue: percent(widget.position + 0.05),
      decreasedValue: percent(widget.position - 0.05),
      onIncrease: () => nudge(0.05),
      onDecrease: () => nudge(-0.05),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragDown: (d) {
          setState(() => _touching = true);
          _seek(d.localPosition.dx);
        },
        onHorizontalDragUpdate: (d) => _seek(d.localPosition.dx),
        onHorizontalDragEnd: (_) => _end(),
        onHorizontalDragCancel: _end,
        child: SpringBuilder(
          value: _touching ? 1 : 0,
          spring: MotionSprings.snappy,
          builder: (context, touch, _) => CustomPaint(
            size: Size.fromHeight(widget.height),
            painter: _WavePainter(
              samples: widget.samples,
              position: widget.position.clamp(0, 1),
              touch: touch,
              x: _x,
              config: widget,
              ahead: widget.color ?? scheme.onSurface.withValues(alpha: 0.26),
              played: widget.playedColor ?? scheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.samples,
    required this.position,
    required this.touch,
    required this.x,
    required this.config,
    required this.ahead,
    required this.played,
  });

  final List<double> samples;
  final double position;
  final double touch;
  final double x;
  final WaveformScrubber config;
  final Color ahead;
  final Color played;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;
    final pitch = config.barWidth + config.gap;
    final n = math.max(1, ((size.width + config.gap) / pitch).floor());
    final start = (size.width - (n * pitch - config.gap)) / 2;
    final playhead = size.width * position;
    final bars = Path();
    // Leave headroom for the swell.
    final room = math.max(0.0, size.height - 6) / (1 + config.swell);
    for (var i = 0; i < n; i++) {
      // Loudest sample in the span, so short sounds are never lost.
      final from = samples.length * i ~/ n;
      final to = math.max(from + 1, samples.length * (i + 1) ~/ n);
      var level = 0.0;
      for (var s = from; s < to && s < samples.length; s++) {
        level = math.max(level, samples[s]);
      }
      final left = start + i * pitch;
      final d = (left + config.barWidth / 2 - x) / math.max(1, config.reach);
      final near = math.exp(-d * d) * touch;
      final h = math.min(
        size.height,
        math.max(config.barWidth, room * level * (1 + config.swell * near)) +
            6 * near,
      );
      bars.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, (size.height - h) / 2, config.barWidth, h),
          Radius.circular(config.barWidth / 2),
        ),
      );
    }
    // The boundary falls inside a bar, so progress is continuous.
    canvas
      ..drawPath(bars, Paint()..color = ahead)
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, playhead, size.height))
      ..drawPath(bars, Paint()..color = played)
      ..restore();
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.position != position ||
      old.touch != touch ||
      old.x != x ||
      old.samples != samples ||
      old.played != played ||
      old.ahead != ahead ||
      old.config != config;
}
