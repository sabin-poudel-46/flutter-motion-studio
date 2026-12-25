import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// Lettering whose weight travels through it like a wave.
///
/// Letters fatten and slim down while every line keeps its exact width. A
/// finger makes the letters near it heavy. Needs a variable font with a weight
/// axis; other fonts step through the weights they have.
class WeightWave extends StatefulWidget {
  /// Creates lettering that fits its box.
  const WeightWave(
    this.text, {
    super.key,
    this.style = const TextStyle(),
    this.minWeight = 400,
    this.maxWeight = 900,
    this.speed = 1,
    this.waves = 1,
    this.reach = 90,
    this.lineHeight = 0.86,
  });

  /// The words. Line breaks are kept and every line is set to the same width.
  final String text;

  /// Font and colour. The size is chosen to fit.
  final TextStyle style;

  /// Lightest weight.
  final double minWeight;

  /// Heaviest weight.
  final double maxWeight;

  /// Speed of the wave. Zero leaves only the finger.
  final double speed;

  /// Waves across a line.
  final double waves;

  /// Distance at which a finger is felt.
  final double reach;

  /// Distance between lines as a multiple of their size.
  final double lineHeight;

  @override
  State<WeightWave> createState() => _WeightWaveState();
}

class _WeightWaveState extends State<WeightWave>
    with MotionTickers, SceneClock {
  final Map<(String, int), TextPainter> _letters = {};
  Offset? _finger;
  Offset _press = Offset.zero;
  double _grip = 0;
  double _phase = 0.6;

  static const double _em = 100;

  /// A letter at one of the weights in steps of ten, laid out once.
  TextPainter _letter(String char, double weight) {
    final w = (weight / 10).round() * 10;
    return _letters[(char, w)] ??= TextPainter(
      text: TextSpan(
        text: char,
        style: widget.style.copyWith(
          fontSize: _em,
          height: 1,
          fontWeight: FontWeight.values[((w / 100).round() - 1).clamp(0, 8)],
          fontVariations: [
            for (final v
                in widget.style.fontVariations ?? const <FontVariation>[])
              if (v.axis != 'wght') v,
            FontVariation('wght', w.toDouble()),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  void _forget() {
    for (final p in _letters.values) {
      p.dispose();
    }
    _letters.clear();
  }

  @override
  void didUpdateWidget(WeightWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _forget();
    wake();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  @override
  bool get awake => widget.speed > 0 || _finger != null || _grip > 0.003;

  @override
  void advance(double dt) {
    _phase += dt * widget.speed;
    final finger = _finger;
    if (finger != null) _press += (finger - _press) * math.min(1, dt * 16);
    _grip += ((finger == null ? 0 : 1) - _grip) * math.min(1, dt * 7);
  }

  void _hold(Offset? at) {
    if (still) {
      _grip = at == null ? 0 : 1;
      _press = at ?? _press;
    } else if (_finger == null && _grip < 0.05) {
      _press = at ?? _press;
    }
    _finger = at;
    wake();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.text.replaceAll('\n', ' '),
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _hold(e.localPosition),
      onPointerMove: (e) => _hold(e.localPosition),
      onPointerUp: (_) => _hold(null),
      onPointerCancel: (_) => _hold(null),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _WavePainter(this, widget, frame),
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.wave, this.config, Listenable frame)
    : super(repaint: frame);
  final _WeightWaveState wave;
  final WeightWave config;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = [
      for (final l in config.text.split('\n'))
        if (l.trim().isNotEmpty) l.trim().characters.toList(),
    ];
    if (lines.isEmpty || size.isEmpty) return;
    const em = _WeightWaveState._em;
    // Each line is sized so that, at its heaviest, it just fills the width.
    final sizes = <double>[];
    for (final line in lines) {
      var full = 0.0;
      for (final c in line) {
        full += wave
            ._letter(c, config.minWeight * 0.3 + config.maxWeight * 0.7)
            .width;
      }
      sizes.add(size.width / math.max(1, full) * em);
    }
    var tall = 0.0;
    for (final s in sizes) {
      tall += s * config.lineHeight;
    }
    final fit = math.min(1.0, size.height / tall);
    var y = (size.height - tall * fit) / 2;
    for (final (row, line) in lines.indexed) {
      final font = sizes[row] * fit, k = font / em;
      final width = size.width * fit;
      final left = (size.width - width) / 2;
      final mid = y + font * config.lineHeight / 2;
      final n = line.length;
      final weights = List<double>.filled(n, 0);
      var used = 0.0;
      for (var i = 0; i < n; i++) {
        final u = (i + 0.5) / n;
        final x = left + u * width;
        var w =
            0.5 +
            0.5 *
                math.sin(
                  u * math.pi * 2 * config.waves -
                      wave._phase * 2.1 +
                      row * 1.15,
                );
        if (config.speed == 0) w = 0.15;
        final d2 =
            math.pow(x - wave._press.dx, 2) + math.pow(mid - wave._press.dy, 2);
        final near = math.exp(-d2 / (config.reach * config.reach));
        w = w * (1 - wave._grip * 0.8) + near * wave._grip;
        weights[i] =
            config.minWeight +
            (config.maxWeight - config.minWeight) * w.clamp(0.0, 1.0);
        used += wave._letter(line[i], weights[i]).width * k;
      }
      // What the thin letters give up is shared out as space, so both edges of
      // the block stay put.
      final space = n < 2 ? 0.0 : (width - used) / (n - 1);
      var x = left + (n < 2 ? (width - used) / 2 : 0);
      for (var i = 0; i < n; i++) {
        final letter = wave._letter(line[i], weights[i]);
        canvas
          ..save()
          ..translate(x, y - font * (1 - config.lineHeight) / 2)
          ..scale(k);
        letter.paint(canvas, Offset.zero);
        canvas.restore();
        x += letter.width * k + space;
      }
      y += font * config.lineHeight;
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.config != config;
}
