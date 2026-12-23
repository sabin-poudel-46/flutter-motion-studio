import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';

/// An opening title in moving type.
///
/// Each word gets a scene of its own: letters rise out of a line, rows of the
/// word slide against each other and close up, a word flies in turning. Fields
/// of colour cut from one to the next, and at the end all words stand together.
class TitleSequence extends StatefulWidget {
  /// Creates a sequence that fills its box.
  const TitleSequence({
    super.key,
    required this.words,
    this.style = const TextStyle(fontWeight: FontWeight.w900),
    this.inks = const [Color(0xFFF6EFE0), Color(0xFF17161C), Color(0xFFF6EFE0)],
    this.fields = const [
      Color(0xFFE23D28),
      Color(0xFFF4B731),
      Color(0xFF1F4FD8),
    ],
    this.beat = const Duration(milliseconds: 1500),
    this.speed = 1,
    this.replay,
    this.onArrived,
  }) : assert(words.length > 0, 'there must be something to say');

  /// The words, one scene each. Short ones look best.
  final List<String> words;

  /// Font. Size and colour are chosen for you.
  final TextStyle style;

  /// Colour of the type on each field.
  final List<Color> inks;

  /// Background of each scene.
  final List<Color> fields;

  /// Length of a scene.
  final Duration beat;

  /// Playback rate.
  final double speed;

  /// A new value plays the sequence from the start.
  final Object? replay;

  /// Called when the last frame stands.
  final VoidCallback? onArrived;

  @override
  State<TitleSequence> createState() => _TitleSequenceState();
}

class _TitleSequenceState extends State<TitleSequence>
    with SingleTickerProviderStateMixin, SceneClock, StoryClock {
  final Map<String, TextPainter> _type = {};

  double get _beat => math.max(0.3, widget.beat.inMilliseconds / 1000);

  @override
  double get pace => widget.speed;

  // The final frame takes a little longer to assemble than a scene.
  @override
  double get length => _beat * widget.words.length + 1.7;

  @override
  void arrived() => widget.onArrived?.call();

  @override
  void didUpdateWidget(TitleSequence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _forget();
    if (oldWidget.replay != widget.replay) restart();
    wake();
  }

  void _forget() {
    for (final p in _type.values) {
      p.dispose();
    }
    _type.clear();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  /// [text] in white at 100 points. Colour is laid over it when painting.
  TextPainter word(String text, Color color) =>
      _type['$text ${color.toARGB32()}'] ??= TextPainter(
        text: TextSpan(
          text: text,
          style: widget.style.copyWith(fontSize: 100, height: 1, color: color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.words.join(' '),
    image: true,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _TitlePainter(this, widget, frame),
      ),
    ),
  );
}

class _TitlePainter extends CustomPainter {
  _TitlePainter(this.film, this.config, Listenable frame)
    : super(repaint: frame);
  final _TitleSequenceState film;
  final TitleSequence config;

  static const _snap = Cubic(0.16, 1, 0.3, 1);
  static const _cut = Cubic(0.8, 0, 0.16, 1);

  Color _field(int i) => config.fields[i % config.fields.length];
  Color _ink(int i) => config.inks[i % config.inks.length];

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.clipRect(box);
    final beat = film._beat;
    final n = config.words.length;
    final at = film.time / beat;
    // The next field comes in over the end of the scene before it.
    const overlap = 0.26;
    for (var i = 0; i < n; i++) {
      final from = i == 0 ? 0.0 : i - overlap;
      if (at < from || at > i + 1.05) continue;
      final enter = i == 0
          ? 1.0
          : _cut.transform(((at - from) / (overlap + 0.12)).clamp(0, 1));
      canvas
        ..save()
        ..clipPath(_shape(i, enter, size))
        ..drawRect(box, Paint()..color = _field(i));
      _scene(canvas, size, i, (at - i).clamp(-1.0, 1.0));
      canvas.restore();
    }
    final close = film.time - beat * n + beat * overlap;
    if (close > 0) _finale(canvas, size, close);
  }

  /// The way in for the field of scene [i].
  Path _shape(int i, double u, Size size) {
    final box = Offset.zero & size;
    if (u >= 1) return Path()..addRect(box);
    switch (i % 3) {
      case 1:
        // Bars shut from both sides, one after another.
        final path = Path();
        const bars = 6;
        for (var b = 0; b < bars; b++) {
          final own = (u * 1.5 - b / bars * 0.5).clamp(0.0, 1.0);
          final w = size.width * own;
          path.addRect(
            Rect.fromLTWH(
              b.isEven ? 0 : size.width - w,
              size.height * b / bars - 0.5,
              w,
              size.height / bars + 1,
            ),
          );
        }
        return path;
      case 2:
        // A disc that rolls up from below.
        final r = size.longestSide * 1.1 * u;
        return Path()..addOval(
          Rect.fromCircle(
            center: Offset(size.width / 2, size.height * (1.15 - 0.65 * u)),
            radius: r,
          ),
        );
      default:
        // A slanted edge.
        final lean = size.height * 0.4;
        final x = (size.width + lean) * u;
        return Path()..addPolygon([
          Offset.zero,
          Offset(x, 0),
          Offset(x - lean, size.height),
          Offset(-lean, size.height),
        ], true);
    }
  }

  void _scene(Canvas canvas, Size size, int i, double u) {
    final text = config.words[i];
    switch (i % 3) {
      case 0:
        _rise(canvas, size, text, _ink(i), u);
      case 1:
        _shutters(canvas, size, text, _ink(i), _field(i), u);
      default:
        _fly(canvas, size, text, _ink(i), u);
    }
  }

  /// Letters climb out of a line that opens first.
  void _rise(Canvas canvas, Size size, String text, Color ink, double u) {
    final letters = [for (final c in text.characters) film.word(c, ink)];
    var width = 0.0;
    for (final l in letters) {
      width += l.width;
    }
    final k = math.min(size.width * 0.84 / width, size.height * 0.5 / 100);
    final tall = 100 * k;
    final base = size.height / 2 + tall * 0.46;
    final rule = _snap.transform((u / 0.3).clamp(0, 1));
    final leave = _cut.transform(((u - 0.72) / 0.3).clamp(0, 1));
    final half = width * k / 2;
    canvas.drawRect(
      Rect.fromLTRB(
        size.width / 2 - half * rule,
        base,
        size.width / 2 + half * rule,
        base + math.max(2, tall * 0.045),
      ),
      Paint()..color = ink,
    );
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, base - tall * 1.3, size.width, base));
    var x = size.width / 2 - half;
    for (var i = 0; i < letters.length; i++) {
      final own = i / letters.length;
      final up = _snap.transform(((u - 0.1 - own * 0.16) / 0.4).clamp(0, 1));
      // Rises past the line, and goes on through the top of its window.
      final y = base - tall * (0.92 * up + 1.5 * leave * (1 + own * 0.6));
      canvas
        ..save()
        ..translate(x, y)
        ..scale(k)
        ..translate(0, 0)
        ..skew(0, (1 - up) * 0.35);
      letters[i].paint(canvas, Offset.zero);
      canvas.restore();
      x += letters[i].width * k;
    }
    canvas.restore();
  }

  /// Rows of the word pass each other, then all but one fold away.
  void _shutters(
    Canvas canvas,
    Size size,
    String text,
    Color ink,
    Color field,
    double u,
  ) {
    final word = film.word(text, ink);
    final k = size.width * 0.86 / word.width;
    const rows = 5;
    final fold = _cut.transform(((u - 0.34) / 0.36).clamp(0, 1));
    final small = size.height / rows;
    final big = math.min(size.height * 0.62, 100 * k * 0.9);
    // What the middle row gains, the others lose.
    final mid = small + (big - small) * fold;
    final rest = (size.height - mid) / (rows - 1);
    final settle = 1 - math.exp(-(u + 0.26) * 4.6);
    var y = 0.0;
    for (var r = 0; r < rows; r++) {
      final h = r == rows ~/ 2 ? mid : rest;
      final focus = r == rows ~/ 2;
      final way = r.isEven ? 1.0 : -1.0;
      final slide = way * size.width * (0.55 * (1 - settle));
      final part = focus ? 0.0 : way * size.width * 1.1 * fold;
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(0, y - 0.4, size.width, h + 0.8));
      if (!focus) {
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, h),
          Paint()
            ..color = Color.lerp(field, ink, r.isOdd ? 0 : 0.05 * (1 - fold))!,
        );
      }
      // Rows are cut from a letter height that fits them, so type is stretched
      // and squeezed like rubber.
      final stretch = h / 78;
      canvas
        ..translate(size.width / 2 + slide + part, y + h / 2)
        ..scale(k, stretch);
      word.paint(canvas, Offset(-word.width / 2, -53));
      canvas.restore();
      y += h;
    }
  }

  /// The word comes from far in front, turning, and lands with a jolt.
  void _fly(Canvas canvas, Size size, String text, Color ink, double u) {
    final word = film.word(text, ink);
    final k = math.min(size.width * 0.8 / word.width, size.height * 0.5 / 100);
    final land = _snap.transform(((u + 0.2) / 0.62).clamp(0, 1));
    final leave = Curves.easeInCubic.transform(((u - 0.62) / 0.38).clamp(0, 1));
    final scale = k * (1 + 5 * (1 - land)) * (1 + 0.05 * u);
    final centre = size.center(Offset.zero);
    // Echoes trail behind and catch up.
    for (var e = 4; e >= 0; e--) {
      final lag = e * 0.055 * (1 - land) + e * 0.11 * leave;
      canvas
        ..save()
        ..translate(centre.dx, centre.dy + size.height * lag * 1.4)
        ..rotate(-0.55 * (1 - land) - 0.02 - lag * 0.5)
        ..scale(scale * (1 - lag * 0.6));
      final alpha = e == 0 ? 1.0 : (1 - land + leave) * (0.42 - e * 0.08);
      if (alpha > 0.01) {
        final faded = e == 0
            ? word
            : film.word(
                text,
                ink.withValues(alpha: (alpha.clamp(0, 1) * 8).round() / 8),
              );
        faded.paint(canvas, Offset(-word.width / 2, -53));
      }
      canvas.restore();
    }
  }

  /// All words, one under the other, each as wide as the block.
  void _finale(Canvas canvas, Size size, double s) {
    final box = Offset.zero & size;
    final n = config.words.length;
    final ground = _ink(1), paper = _ink(0);
    final enter = _cut.transform((s / 0.55).clamp(0, 1));
    // Blades of every colour go by before the dark one stays.
    for (var i = 0; i <= config.fields.length; i++) {
      final last = i == config.fields.length;
      final own = _cut.transform(((s - i * 0.09) / 0.55).clamp(0, 1));
      final h = size.height * own;
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - h, size.width, h + 1),
        Paint()..color = last ? ground : _field(i),
      );
    }
    if (enter < 0.4) return;
    final width = size.width * 0.78;
    var tall = 0.0;
    final scales = <double>[];
    for (final w in config.words) {
      final k = math.min(width / film.word(w, paper).width, size.height / 180);
      scales.add(k);
      tall += k * 78;
    }
    final gap = size.shortestSide * 0.035;
    tall += gap * (n - 1);
    final fit = math.min(1.0, size.height * 0.74 / tall);
    var y = (size.height - tall * fit) / 2;
    final left = (size.width - width * fit) / 2;
    for (var i = 0; i < n; i++) {
      final k = scales[i] * fit;
      final h = k * 78;
      final up = _snap.transform(((s - 0.55 - i * 0.12) / 0.75).clamp(0, 1));
      final color = i % 3 == 1 ? _field(1) : paper;
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(0, y - h * 0.03, size.width, h * 1.06))
        ..translate(left, y + h * 1.15 * (1 - up))
        ..scale(k);
      film.word(config.words[i], color).paint(canvas, const Offset(0, -14));
      canvas.restore();
      y += h + gap * fit;
    }
    final rule = _snap.transform(((s - 0.95) / 0.8).clamp(0, 1));
    canvas.drawRect(
      Rect.fromLTWH(left, y + gap * 0.4, width * fit * rule, gap * 0.24),
      Paint()..color = _field(0),
    );
    canvas.clipRect(box);
  }

  @override
  bool shouldRepaint(_TitlePainter old) => old.config != config;
}
