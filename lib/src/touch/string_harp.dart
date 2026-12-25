import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/clock.dart';
import '../core/motion.dart';

/// Strings that can be plucked and strummed.
///
/// A finger bends a string until it slips off, then the string swings, glows and
/// comes to rest. Use [onPluck] to play a sound.
class StringHarp extends StatefulWidget {
  /// Creates a harp that fills its box.
  const StringHarp({
    super.key,
    this.strings = 12,
    this.colors = const [
      Color(0xFFFF6B5E),
      Color(0xFFFFC35B),
      Color(0xFF5FD8B4),
      Color(0xFF6FA8FF),
    ],
    this.restColor = const Color(0xFF6D7390),
    this.sustain = const Duration(milliseconds: 1900),
    this.give = 26,
    this.onPluck,
    this.semanticLabel = 'Strings',
  });

  /// Number of strings.
  final int strings;

  /// Colours of ringing strings, from the first to the last.
  final List<Color> colors;

  /// Colour of a string at rest.
  final Color restColor;

  /// How long a string rings.
  final Duration sustain;

  /// How far a string bends before it slips off the finger.
  final double give;

  /// Called with the string and the force, from 0 to 1.
  final void Function(int string, double force)? onPluck;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<StringHarp> createState() => _StringHarpState();
}

class _Cord {
  double swing = 0, phase = 0, glow = 0;

  /// Where along the string it was plucked, from 0 to 1.
  double at = 0.5;

  /// How far a finger is holding it away.
  double bend = 0;
  int? finger;
}

class _StringHarpState extends State<StringHarp>
    with MotionTickers, SceneClock {
  late List<_Cord> _cords = List.generate(widget.strings, (_) => _Cord());
  final Map<int, Offset> _fingers = {};
  Size _size = Size.zero;

  @override
  void didUpdateWidget(StringHarp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.strings != widget.strings) {
      _cords = List.generate(widget.strings, (_) => _Cord());
    }
  }

  @override
  bool get awake =>
      _cords.any((c) => c.swing > 0.05 || c.glow > 0.004 || c.finger != null);

  double xOf(int i, Size size) =>
      size.width * (i + 0.8) / (widget.strings + 0.6);

  @override
  void advance(double dt) {
    final sustain = math.max(0.1, widget.sustain.inMilliseconds / 1000);
    for (final (i, c) in _cords.indexed) {
      // Shorter strings swing faster. Slow enough to be seen, unlike real ones.
      c
        ..phase += dt * (34 + 30 * i / widget.strings)
        ..swing *= math.exp(-dt * 3.4 / sustain)
        ..glow *= math.exp(-dt * 2.6 / sustain);
      if (c.finger == null) c.bend *= math.exp(-dt * 60);
    }
  }

  @override
  void settle() {
    for (final c in _cords) {
      if (c.finger == null) c.bend = 0;
      c
        ..swing = 0
        ..glow = c.finger == null ? 0 : 1;
    }
  }

  void _release(int i, {bool quiet = false}) {
    final c = _cords[i];
    final force = (c.bend.abs() / widget.give).clamp(0.0, 1.0);
    c
      ..finger = null
      ..swing = math.max(c.swing, c.bend.abs() * 0.62)
      // Starts from where the finger left it.
      ..phase = c.bend < 0 ? math.pi : 0
      ..bend = 0
      ..glow = math.max(c.glow, 0.35 + 0.65 * force);
    if (!quiet && force > 0.08) widget.onPluck?.call(i, force);
  }

  void _move(int pointer, Offset to) {
    final from = _fingers[pointer] ?? to;
    _fingers[pointer] = to;
    for (var i = 0; i < _cords.length; i++) {
      final c = _cords[i];
      final x = xOf(i, _size);
      if (c.finger == pointer) {
        c.bend = to.dx - x;
        if (c.bend.abs() > widget.give) {
          c.bend = c.bend.sign * widget.give;
          _release(i);
        }
        continue;
      }
      // Crossed since the last event, however far that was.
      final crossed = (from.dx - x) * (to.dx - x) < 0;
      if (!crossed || c.finger != null) continue;
      c
        ..at = (to.dy / math.max(1, _size.height)).clamp(0.12, 0.88)
        ..finger = pointer
        ..bend = to.dx - x;
      if (c.bend.abs() > widget.give) {
        c.bend = c.bend.sign * widget.give;
        _release(i);
      }
    }
    wake();
  }

  void _up(PointerEvent e) {
    _fingers.remove(e.pointer);
    for (var i = 0; i < _cords.length; i++) {
      if (_cords[i].finger == e.pointer) _release(i);
    }
    wake();
  }

  void _down(PointerDownEvent e) {
    _fingers[e.pointer] = e.localPosition;
    // A tap on a string plucks it too.
    for (var i = 0; i < _cords.length; i++) {
      final off = e.localPosition.dx - xOf(i, _size);
      if (off.abs() < math.min(14, _size.width / _cords.length / 2)) {
        _cords[i]
          ..at = (e.localPosition.dy / math.max(1, _size.height)).clamp(
            0.12,
            0.88,
          )
          ..finger = e.pointer
          ..bend = off == 0 ? 6 : off.sign * math.max(6, off.abs());
      }
    }
    wake();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _size = box.biggest;
      return Semantics(
        label: widget.semanticLabel,
        image: true,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: (e) => _move(e.pointer, e.localPosition),
          onPointerUp: _up,
          onPointerCancel: _up,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _HarpPainter(this, widget, frame),
            ),
          ),
        ),
      );
    },
  );
}

class _HarpPainter extends CustomPainter {
  _HarpPainter(this.harp, this.config, Listenable frame)
    : super(repaint: frame);
  final _StringHarpState harp;
  final StringHarp config;

  @override
  void paint(Canvas canvas, Size size) {
    final n = harp._cords.length;
    // Pins follow a curve, long strings on the left as on a real harp.
    double top(double u) => size.height * (0.07 + 0.2 * u * u);
    double foot(double u) => size.height * (0.94 - 0.13 * u);
    Color tone(double u) {
      final s = u * (config.colors.length - 1);
      final i = math.min(s.floor(), config.colors.length - 1);
      return Color.lerp(
        config.colors[i],
        config.colors[math.min(i + 1, config.colors.length - 1)],
        s - i,
      )!;
    }

    for (final (i, c) in harp._cords.indexed) {
      final u = n < 2 ? 0.0 : i / (n - 1);
      final x = harp.xOf(i, size);
      final a = Offset(x, top(u)), b = Offset(x, foot(u));
      final length = b.dy - a.dy;
      final color = tone(u);
      final thick = 3.0 - 1.7 * u;
      // Position of the pluck measured along this string.
      final at = ((c.at * size.height - a.dy) / length).clamp(0.1, 0.9);

      const steps = 36;
      List<Offset> shape(double reach) => [
        for (var k = 0; k <= steps; k++)
          _point(c, k / steps, at, reach, a, length),
      ];
      Path line(double reach) => Path()..addPolygon(shape(reach), false);

      if (c.glow > 0.01) {
        // The blur of a string too fast to follow.
        final area = Path()
          ..addPolygon([...shape(1), ...shape(-1).reversed], true);
        final spread = Rect.fromLTRB(
          x - c.swing * 1.3 - 1,
          a.dy,
          x + c.swing * 1.3 + 1,
          b.dy,
        );
        canvas
          ..drawPath(
            area,
            Paint()
              ..shader = ui.Gradient.linear(
                spread.centerLeft,
                spread.centerRight,
                [
                  color.withValues(alpha: 0.5 * c.glow),
                  color.withValues(alpha: 0.1 * c.glow),
                  color.withValues(alpha: 0.5 * c.glow),
                ],
                const [0, 0.5, 1],
              ),
          )
          ..drawPath(
            line(math.cos(c.phase)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = thick * 4
              ..color = color.withValues(alpha: 0.5 * c.glow)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
          );
      }
      canvas.drawPath(
        line(math.cos(c.phase)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = thick
          ..color = Color.lerp(
            Color.lerp(config.restColor, color, 0.25),
            Color.lerp(color, const Color(0xFFFFFFFF), 0.35 * c.glow),
            math.max(c.glow, c.finger == null ? 0 : 0.8),
          )!,
      );
      for (final end in [a, b]) {
        canvas
          ..drawCircle(
            end,
            5.4,
            Paint()..color = Color.lerp(config.restColor, color, c.glow)!,
          )
          ..drawCircle(end, 2, Paint()..color = const Color(0xFF14151F));
      }
    }
  }

  /// Point at [t] along a string that swings [reach] times its full swing.
  Offset _point(
    _Cord c,
    double t,
    double at,
    double reach,
    Offset a,
    double length,
  ) {
    var off = 0.0;
    if (c.bend != 0) {
      // Held: two nearly straight lines that meet under the finger.
      final d = t < at ? t / at : (1 - t) / (1 - at);
      off = c.bend * (1 - math.pow(1 - d, 1.25));
    }
    // Free: the first three ways a string can swing.
    off +=
        c.swing *
        reach *
        (math.sin(t * math.pi) +
            0.34 * math.sin(at * math.pi * 2) * math.sin(t * math.pi * 2) +
            0.18 * math.sin(at * math.pi * 3) * math.sin(t * math.pi * 3));
    return Offset(a.dx + off, a.dy + length * t);
  }

  @override
  bool shouldRepaint(_HarpPainter old) => old.config != config;
}
