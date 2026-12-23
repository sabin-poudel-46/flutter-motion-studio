import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Part of a breath.
enum BreathPhase {
  /// Breathing in.
  inhale,

  /// Holding a full breath.
  hold,

  /// Breathing out.
  exhale,

  /// Resting before the next breath.
  rest,
}

/// A flower that opens and closes at the pace of a breathing exercise.
class BreathingBloom extends StatefulWidget {
  /// Creates a breathing guide.
  const BreathingBloom({
    super.key,
    this.running = true,
    this.inhale = const Duration(seconds: 4),
    this.hold = const Duration(seconds: 2),
    this.exhale = const Duration(seconds: 6),
    this.rest = const Duration(seconds: 1),
    this.size = 260,
    this.petals = 8,
    this.colors = const [Color(0xFF19A7A0), Color(0xFF6FD3B8)],
    this.labels = const {
      BreathPhase.inhale: 'Breathe in',
      BreathPhase.hold: 'Hold',
      BreathPhase.exhale: 'Breathe out',
      BreathPhase.rest: 'Rest',
    },
    this.idleLabel = 'Breathe slowly',
    this.labelStyle,
    this.onPhase,
  }) : assert(petals > 2);

  /// Whether the exercise is under way. Stopping closes the flower gently.
  final bool running;

  /// Time to breathe in.
  final Duration inhale;

  /// Time to hold.
  final Duration hold;

  /// Time to breathe out.
  final Duration exhale;

  /// Pause before the next breath.
  final Duration rest;

  /// Diameter when fully open.
  final double size;

  /// Number of petals.
  final int petals;

  /// Two colours that alternate between petals.
  final List<Color> colors;

  /// What to say in each phase.
  final Map<BreathPhase, String> labels;

  /// Shown while stopped, and always under reduced motion.
  final String idleLabel;

  /// Style of the label in the middle.
  final TextStyle? labelStyle;

  /// Called when a phase begins. A good moment for a haptic tap.
  final ValueChanged<BreathPhase>? onPhase;

  @override
  State<BreathingBloom> createState() => _BreathingBloomState();
}

class _BreathingBloomState extends State<BreathingBloom>
    with TickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: _total,
  )..addListener(_watch);
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: 1,
  );
  BreathPhase? _phase;
  double _from = 0;

  Duration get _total =>
      widget.inhale + widget.hold + widget.exhale + widget.rest;

  /// Current phase and how far through it we are.
  (BreathPhase, double) get _now {
    var t = _cycle.value * _total.inMicroseconds;
    for (final (phase, length) in [
      (BreathPhase.inhale, widget.inhale),
      (BreathPhase.hold, widget.hold),
      (BreathPhase.exhale, widget.exhale),
      (BreathPhase.rest, widget.rest),
    ]) {
      final n = length.inMicroseconds;
      if (n > 0 && t < n) return (phase, t / n);
      t -= n;
    }
    return (BreathPhase.rest, 1);
  }

  /// How open the flower is, from 0 to 1.
  double get _open {
    if (_phase == null) {
      return _from * (1 - Curves.easeInOutSine.transform(_settle.value));
    }
    final (phase, t) = _now;
    return switch (phase) {
      BreathPhase.inhale => Curves.easeInOutSine.transform(t),
      BreathPhase.hold => 1,
      BreathPhase.exhale => 1 - Curves.easeInOutSine.transform(t),
      BreathPhase.rest => 0,
    };
  }

  void _watch() {
    if (!_cycle.isAnimating) return;
    final phase = _now.$1;
    if (phase == _phase) return;
    setState(() => _phase = phase);
    widget.onPhase?.call(phase);
  }

  void _sync() {
    if (widget.running && !Motion.reduced(context)) {
      if (!_cycle.isAnimating) _cycle.repeat();
    } else if (_phase != null) {
      _from = _open;
      _cycle.stop();
      _phase = null;
      _cycle.value = 0;
      Motion.play(context, _settle);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BreathingBloom oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_cycle.duration != _total) {
      final going = _cycle.isAnimating;
      _cycle
        ..stop()
        ..duration = _total;
      if (going) _cycle.repeat();
    }
    if (oldWidget.running != widget.running) _sync();
  }

  @override
  void dispose() {
    _cycle.dispose();
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.colors.length == 2, 'Give an inner and an outer colour');
    final label = _phase == null
        ? widget.idleLabel
        : widget.labels[_phase] ?? '';
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BloomPainter(
                  Listenable.merge([_cycle, _settle]),
                  () => _open,
                  widget.petals,
                  widget.colors,
                ),
              ),
            ),
          ),
          SizedBox(
            width: widget.size * 0.32,
            child: Semantics(
              liveRegion: true,
              child: AnimatedSwitcher(
                duration: Motion.duration(
                  context,
                  const Duration(milliseconds: 700),
                ),
                switchInCurve: const Interval(0.45, 1),
                switchOutCurve: const Interval(0.55, 1),
                child: Text(
                  label,
                  key: ValueKey(label),
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                    fontSize: widget.size * 0.066,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ).merge(widget.labelStyle),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BloomPainter extends CustomPainter {
  _BloomPainter(Listenable time, this.open, this.petals, this.colors)
    : super(repaint: time);

  final double Function() open;
  final int petals;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final o = open();
    final c = size.center(Offset.zero);
    final full = size.shortestSide / 2;
    // Petals slide out from behind one another while the whole flower turns.
    final petal = full * (0.36 + 0.14 * o);
    final reach = full * (0.06 + 0.44 * o);
    canvas.drawCircle(
      c,
      full * (0.44 + 0.56 * o),
      Paint()..color = colors[1].withValues(alpha: 0.16),
    );
    for (var i = 0; i < petals; i++) {
      final a = i / petals * math.pi * 2 + o * math.pi * 0.5;
      canvas.drawCircle(
        c + Offset.fromDirection(a, reach),
        petal,
        Paint()
          ..color = Color.lerp(
            colors[0],
            colors[1],
            i.isEven ? 0.15 : 0.85,
          )!.withValues(alpha: 0.42),
      );
    }
    canvas.drawCircle(
      c,
      full * (0.4 + 0.06 * o),
      Paint()..color = Color.lerp(colors[0], Colors.black, 0.32)!,
    );
  }

  @override
  bool shouldRepaint(_BloomPainter old) =>
      old.petals != petals || old.colors != colors;
}
