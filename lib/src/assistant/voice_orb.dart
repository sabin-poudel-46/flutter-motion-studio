import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// What the assistant is doing.
enum OrbState {
  /// Waiting.
  idle,

  /// Hearing the user.
  listening,

  /// Working on an answer.
  thinking,

  /// Answering aloud.
  speaking,
}

/// A soft body that shows whose turn it is in a voice conversation.
///
/// Listening ripples inwards with the user's voice, thinking turns in on
/// itself, and speaking pushes outwards.
class VoiceOrb extends StatefulWidget {
  /// Creates an orb.
  const VoiceOrb({
    super.key,
    required this.state,
    this.level,
    this.size = 220,
    this.colors = const [
      Color(0xFFFF7A59),
      Color(0xFFFFC46B),
      Color(0xFF7C5CFF),
    ],
    this.sensitivity = 1,
    this.labels = const {
      OrbState.idle: 'Ready',
      OrbState.listening: 'Listening',
      OrbState.thinking: 'Thinking',
      OrbState.speaking: 'Speaking',
    },
  });

  /// Current state.
  final OrbState state;

  /// Reads the audio level from 0 to 1. Polled while listening and speaking.
  /// Without it the orb moves with a gentle rhythm of its own.
  final double Function()? level;

  /// Size of the space it moves in. The body is about two thirds of this.
  final double size;

  /// Colours of the three layers.
  final List<Color> colors;

  /// How strongly it answers to [level].
  final double sensitivity;

  /// Announced to screen readers for each state.
  final Map<OrbState, String> labels;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  double _level = 0;
  double _phase = 0;
  // How much of each state is showing. They always add up to about one.
  late final List<double> _mix = [
    for (final s in OrbState.values) s == widget.state ? 1 : 0,
  ];
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VoiceOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      _level = 0;
      for (final s in OrbState.values) {
        _mix[s.index] = s == widget.state ? 1 : 0;
      }
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    for (final s in OrbState.values) {
      final goal = s == widget.state ? 1.0 : 0.0;
      _mix[s.index] += (goal - _mix[s.index]) * (1 - math.exp(-dt * 5.5));
    }
    final voiced =
        widget.state == OrbState.listening || widget.state == OrbState.speaking;
    final heard = !voiced
        ? 0.0
        : widget.level?.call() ??
              0.45 +
                  0.35 *
                      math.sin(_time.value * 5.2) *
                      math.sin(_time.value * 1.9);
    final goal = (heard * widget.sensitivity).clamp(0.0, 1.0);
    // Rises with a syllable, falls a little slower.
    _level += (goal - _level) * (1 - math.exp(-dt * (goal > _level ? 22 : 9)));
    // Thinking turns faster; adding up angle keeps speed changes smooth.
    _phase += dt * (0.5 + 2.4 * _mix[OrbState.thinking.index] + 1.1 * _level);
    _time.value += dt;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.colors.length == 3, 'Give three colours');
    return Semantics(
      label: widget.labels[widget.state],
      liveRegion: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _OrbPainter(_time, this, widget.colors),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.time, this.orb, this.colors) : super(repaint: time);
  final ValueNotifier<double> time;
  final _VoiceOrbState orb;
  final List<Color> colors;

  /// A closed smooth outline through points at varying radii.
  Path _blob(Offset c, double r, double rough, double phase, double seed) {
    const n = 10;
    final points = [
      for (var i = 0; i < n; i++)
        () {
          final a = i / n * math.pi * 2;
          final bump =
              math.sin(a * 2 + phase * 1.3 + seed) * 0.5 +
              math.sin(a * 3 - phase * 1.7 + seed * 2.3) * 0.5;
          return c + Offset.fromDirection(a, r * (1 + rough * bump));
        }(),
    ];
    final path = Path();
    for (var i = 0; i < n; i++) {
      final p0 = points[(i - 1 + n) % n];
      final p1 = points[i];
      final p2 = points[(i + 1) % n];
      final p3 = points[(i + 2) % n];
      if (i == 0) path.moveTo(p1.dx, p1.dy);
      final a = p1 + (p2 - p0) / 6;
      final b = p2 - (p3 - p1) / 6;
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final c = size.center(Offset.zero);
    final idle = orb._mix[0];
    final listen = orb._mix[1];
    final think = orb._mix[2];
    final speak = orb._mix[3];
    final level = orb._level;
    final phase = orb._phase;
    final unit = size.shortestSide / 2;
    final body =
        unit *
        (0.6 +
            0.012 * math.sin(t * 1.6) * (idle + think) -
            0.07 * think +
            0.11 * level * speak +
            0.035 * level * listen);

    // Rings: drawn in while listening, sent out while speaking.
    for (var i = 0; i < 3; i++) {
      final clock = (t * 0.55 + i / 3) % 1.0;
      void ring(double p, double strength) {
        if (strength < 0.02) return;
        canvas.drawCircle(
          c,
          body + (unit * 0.96 - body) * p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 + 3 * level * (1 - p)
            ..color = colors[1].withValues(
              alpha: strength * 0.5 * math.sin(clock * math.pi),
            ),
        );
      }

      ring(1 - clock, listen * (0.35 + 0.65 * level));
      ring(clock, speak * (0.35 + 0.65 * level));
    }

    final rough =
        0.028 * idle + 0.05 * think + 0.13 * level * (listen + speak) + 0.03;
    canvas.drawCircle(
      c,
      body * (1.24 + 0.12 * level),
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                colors[0].withValues(alpha: 0.34),
                colors[0].withValues(alpha: 0),
              ],
              stops: const [0.62, 1],
            ).createShader(
              Rect.fromCircle(center: c, radius: body * (1.24 + 0.12 * level)),
            ),
    );
    final outline = _blob(c, body, rough, phase, 0);
    canvas
      ..save()
      ..clipPath(outline)
      ..drawPath(outline, Paint()..color = colors[2]);
    // Three lights roam inside the body. Thinking pulls them into orbit.
    for (var i = 0; i < 3; i++) {
      final a = phase * (0.9 + 0.25 * i) + i * 2.1;
      final far = body * (0.34 + 0.16 * think + 0.1 * math.sin(t * 0.7 + i));
      final p =
          c +
          Offset(math.cos(a), math.sin(a * (1 - 0.18 * i * (1 - think)))) * far;
      final r = body * (1.0 - 0.13 * i - 0.12 * think + 0.12 * level);
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colors[(i + 1) % 2].withValues(alpha: 0.95),
              colors[(i + 1) % 2].withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: r)),
      );
    }
    final shine = Rect.fromCircle(
      center: c - Offset(body * 0.32, body * 0.42),
      radius: body * 0.72,
    );
    canvas
      ..drawCircle(
        shine.center,
        shine.width / 2,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.5),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(shine),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.colors != colors;
}
