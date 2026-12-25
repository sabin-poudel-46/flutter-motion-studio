import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// Two planets whose dance draws a rose.
///
/// They circle at speeds in a whole ratio, and a line is left between them at
/// every step. The lines add up to a figure with as many petals as the ratio
/// asks for. When it closes, the whole drawing lights up.
class PlanetDance extends StatefulWidget {
  /// Creates a drawing that fits its box.
  const PlanetDance({
    super.key,
    this.outerLaps = 8,
    this.innerLaps = 13,
    this.innerRadius = 0.62,
    this.lines = 620,
    this.colors = const [
      Color(0xFF6C7BFF),
      Color(0xFFE879A6),
      Color(0xFFFFC470),
    ],
    this.groundColor = const Color(0xFF0D0B1E),
    this.speed = 1,
    this.replay,
    this.onArrived,
  }) : assert(outerLaps > 0 && innerLaps > 0, 'both have to move');

  /// Laps of the outer planet until the figure closes.
  final int outerLaps;

  /// Laps of the inner planet in the same time. Eight to thirteen is close to
  /// Earth and Venus.
  final int innerLaps;

  /// Radius of the inner orbit, where the outer one is 1.
  final double innerRadius;

  /// Lines in the finished figure.
  final int lines;

  /// Colours of the lines from the first to the last.
  final List<Color> colors;

  /// Background.
  final Color groundColor;

  /// Playback rate.
  final double speed;

  /// A new value draws the figure from the start.
  final Object? replay;

  /// Called when the figure has closed.
  final VoidCallback? onArrived;

  @override
  State<PlanetDance> createState() => _PlanetDanceState();
}

class _PlanetDanceState extends State<PlanetDance>
    with MotionTickers, SceneClock, StoryClock {
  static const start = 1.7, close = 10.7;

  @override
  double get pace => widget.speed;

  @override
  double get length => close;

  @override
  bool get lingers => true;

  @override
  void arrived() => widget.onArrived?.call();

  @override
  void didUpdateWidget(PlanetDance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replay != widget.replay) restart();
    wake();
  }

  /// Share of the figure that has been drawn. Picks up speed, then lands.
  double get drawn {
    final u = part(start, close);
    return u < 1 ? u + 0.06 * math.sin(u * math.pi * 2) * -1 : 1;
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _DancePainter(this, widget, frame),
    ),
  );
}

class _DancePainter extends CustomPainter {
  _DancePainter(this.dance, this.config, Listenable frame)
    : super(repaint: frame);
  final _PlanetDanceState dance;
  final PlanetDance config;

  /// The lines, sorted into bands of one colour each. Built once per size.
  static const _bands = 24;
  final List<Float32List> _threads = [];
  Size? _built;

  Color _tone(double t) {
    final s = t.clamp(0.0, 1.0) * (config.colors.length - 1);
    final i = math.min(s.floor(), config.colors.length - 1);
    return Color.lerp(
      config.colors[i],
      config.colors[math.min(i + 1, config.colors.length - 1)],
      s - i,
    )!;
  }

  Offset _outer(double u, double r) => Offset.fromDirection(
    -math.pi / 2 + u * config.outerLaps * math.pi * 2,
    r,
  );

  Offset _inner(double u, double r) => Offset.fromDirection(
    -math.pi / 2 + u * config.innerLaps * math.pi * 2,
    r * config.innerRadius,
  );

  void _build(Size size, double r) {
    _built = size;
    _threads.clear();
    final each = math.max(1, (config.lines / _bands).ceil());
    for (var b = 0; b < _bands; b++) {
      final list = Float32List(each * 4);
      for (var i = 0; i < each; i++) {
        final u = (b * each + i) / (_bands * each);
        final p = _outer(u, r), q = _inner(u, r);
        list
          ..[i * 4] = p.dx
          ..[i * 4 + 1] = p.dy
          ..[i * 4 + 2] = q.dx
          ..[i * 4 + 3] = q.dy;
      }
      _threads.add(list);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.405;
    if (_built != size) _build(size, r);
    final t = dance.time;
    final drawn = dance.drawn;
    final done = math.max(0.0, t - _PlanetDanceState.close);
    // The figure lights up as it closes and then breathes.
    final lit = dance.over
        ? math.exp(-done * 1.1) * 0.9 + 0.12 * math.sin(done * 0.9) + 0.12
        : 0.0;

    canvas
      ..clipRect(box)
      ..drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.radial(c, size.longestSide * 0.62, [
            Color.lerp(config.groundColor, _tone(0.3), 0.13 + 0.1 * lit)!,
            config.groundColor,
          ]),
      )
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(1 + 0.02 * math.max(0, lit));

    // A dial of ticks, one long tick per petal, turning slowly.
    final petals = (config.innerLaps - config.outerLaps).abs();
    final dial = dance.part(0, 1.6, Curves.easeOutCubic);
    canvas
      ..save()
      ..rotate(t * 0.02 - (1 - dial) * 1.2);
    final ticks = math.max(1, petals) * 24;
    for (final long in const [false, true]) {
      final list = Float32List(ticks * 4);
      for (var i = 0; i < ticks; i++) {
        if ((i % 24 == 0) != long) continue;
        final show = ((dial * 1.5 - i / ticks * 0.5)).clamp(0.0, 1.0);
        final d = Offset.fromDirection(i / ticks * math.pi * 2 - math.pi / 2);
        final from = d * r * 1.09;
        final to = d * r * (1.09 + (long ? 0.05 : 0.02) * show);
        list
          ..[i * 4] = from.dx
          ..[i * 4 + 1] = from.dy
          ..[i * 4 + 2] = to.dx
          ..[i * 4 + 3] = to.dy;
      }
      canvas.drawRawPoints(
        ui.PointMode.lines,
        list,
        Paint()
          ..strokeWidth = long ? 1.6 : 0.9
          ..color = _tone(0.6).withValues(alpha: (long ? 0.95 : 0.4) * dial),
      );
    }
    canvas.restore();

    // The two orbits open from the top.
    for (final (i, orbit) in [r, r * config.innerRadius].indexed) {
      final open = dance.part(
        0.3 + i * 0.3,
        1.6 + i * 0.2,
        Curves.easeInOutCubic,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: orbit),
        -math.pi / 2,
        math.pi * 2 * open,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _tone(i == 0 ? 0 : 1).withValues(alpha: 0.5),
      );
    }

    // Threads already spun, plus the part of the band being spun right now.
    final reached = drawn * _bands;
    for (var b = 0; b < _threads.length; b++) {
      if (b >= reached) break;
      final all = _threads[b];
      final part = (reached - b).clamp(0.0, 1.0);
      final count = (all.length ~/ 4 * part).floor() * 4;
      if (count == 0) continue;
      final fresh = math.exp(-(reached - b) * 0.55) * (1 - drawn * drawn);
      // On closing, light runs through the threads in the order they were spun.
      final run = dance.over
          ? math.exp(-math.pow((done * 1.6 - b / _bands) / 0.16, 2))
          : 0.0;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        part < 1 ? Float32List.sublistView(all, 0, count) : all,
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeWidth = size.shortestSide / 460
          ..color =
              Color.lerp(
                _tone(b / _bands),
                const Color(0xFFFFFFFF),
                0.35 * run,
              )!.withValues(
                alpha: (0.3 + 0.3 * fresh + 0.14 * lit + 0.35 * run).clamp(
                  0,
                  1,
                ),
              ),
      );
    }

    // The planets, and the thread between them.
    final body = dance.part(1.1, 1.9, Curves.easeOutBack);
    if (body > 0) {
      final u = dance.over
          // They sail on at an easy pace.
          ? 1 + done * 0.012
          : drawn;
      final a = _outer(u, r), b = _inner(u, r);
      final hold =
          1 -
          dance.part(_PlanetDanceState.close, _PlanetDanceState.close + 0.8);
      if (hold > 0 && t > _PlanetDanceState.start) {
        canvas.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = 2
            ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.9 * hold),
        );
      }
      for (final (at, tone, big) in [
        (a, _tone(0), 0.034),
        (b, _tone(1), 0.045),
      ]) {
        final s = r * big * body;
        canvas
          ..drawCircle(
            at,
            s * 4,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.radial(at, s * 4, [
                tone.withValues(alpha: 0.6),
                tone.withValues(alpha: 0),
              ]),
          )
          ..drawCircle(
            at,
            s,
            Paint()
              // The sun in the middle lights the side that faces it.
              ..shader = ui.Gradient.radial(
                at - at / at.distance * s * 0.6,
                s * 1.7,
                [
                  Color.lerp(tone, const Color(0xFFFFFFFF), 0.75)!,
                  tone,
                  Color.lerp(tone, config.groundColor, 0.6)!,
                ],
                const [0, 0.5, 1],
              ),
          );
      }
    }
    final sun = dance.part(0, 0.9, Curves.easeOutBack);
    final warm = r * (0.05 + 0.012 * lit) * sun;
    if (warm > 0) {
      canvas
        ..drawCircle(
          Offset.zero,
          warm * 5,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(Offset.zero, warm * 5, [
              _tone(1).withValues(alpha: (0.55 + 0.4 * lit).clamp(0, 1)),
              _tone(1).withValues(alpha: 0),
            ]),
        )
        ..drawCircle(
          Offset.zero,
          warm,
          Paint()..color = Color.lerp(_tone(1), const Color(0xFFFFFFFF), 0.65)!,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DancePainter old) => old.config != config;
}
