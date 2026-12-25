import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One field of a [PrizeWheel].
class PrizeSlice {
  /// Creates a field.
  const PrizeSlice(this.label, this.color, [this.textColor = Colors.white]);

  /// Text on the field.
  final String label;

  /// Field colour.
  final Color color;

  /// Text colour.
  final Color textColor;
}

/// A wheel that spins to a result you decide, with a pointer that ticks.
///
/// Call [PrizeWheelState.spinTo] through a [GlobalKey]. The result is chosen
/// by your code, never by the animation.
class PrizeWheel extends StatefulWidget {
  /// Creates a wheel.
  const PrizeWheel({
    super.key,
    required this.slices,
    this.onStopped,
    this.onTick,
    this.size = 290,
    this.turns = 5,
    this.duration = const Duration(milliseconds: 4200),
    this.rimColor = const Color(0xFF2B2140),
    this.pointerColor = const Color(0xFFFFD166),
    this.semanticLabel = 'Prize wheel',
  });

  /// Fields, clockwise.
  final List<PrizeSlice> slices;

  /// Called with the field under the pointer once it has stopped.
  final ValueChanged<int>? onStopped;

  /// Called each time a peg passes the pointer, for sound or haptics.
  final VoidCallback? onTick;

  /// Diameter, pointer included.
  final double size;

  /// Full turns before it stops.
  final int turns;

  /// Length of a spin.
  final Duration duration;

  /// Rim colour.
  final Color rimColor;

  /// Pointer and hub colour.
  final Color pointerColor;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<PrizeWheel> createState() => PrizeWheelState();
}

/// Spins a [PrizeWheel].
class PrizeWheelState extends State<PrizeWheel> with MotionTickers {
  /// Created by [PrizeWheel]. Reach it through a [GlobalKey].
  PrizeWheelState();

  late final AnimationController _spin =
      AnimationController(vsync: this, duration: widget.duration, value: 1)
        ..addListener(_tick)
        ..addStatusListener((s) {
          if (s.isCompleted && _target != null) {
            final won = _target!;
            _target = null;
            setState(() => _won = won);
            widget.onStopped?.call(won);
          }
        });
  double _from = 0;
  double _to = 0;
  int? _target;
  int? _won;
  int _peg = 0;

  /// Whether the wheel is turning.
  bool get isSpinning => _spin.isAnimating;

  // Leaves fast, then loses speed like something heavy.
  static const _curve = Cubic(0.12, 0.62, 0.12, 1);

  double get _angle => _from + (_to - _from) * _curve.transform(_spin.value);

  /// Spins to the slice at [index]. Ignored while already spinning.
  void spinTo(int index) {
    if (isSpinning || widget.slices.isEmpty) return;
    final n = widget.slices.length;
    final field = math.pi * 2 / n;
    _from = _angle % (math.pi * 2);
    // Lands off centre by a fixed amount per spin, so it does not look placed.
    final off = math.sin(_to * 7.3 + index) * 0.3;
    final rest = -(index + 0.5 + off) * field;
    _to =
        _from +
        (rest - _from) % (math.pi * 2) +
        math.pi * 2 * math.max(1, widget.turns);
    _target = index;
    _peg = (_from / field).floor();
    setState(() => _won = null);
    _spin.duration = widget.duration;
    Motion.play(context, _spin);
  }

  void _tick() {
    if (!_spin.isAnimating || widget.slices.isEmpty) return;
    final peg = (_angle / (math.pi * 2 / widget.slices.length)).floor();
    if (peg != _peg) {
      _peg = peg;
      widget.onTick?.call();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final won = _won;
    return Semantics(
      label: widget.semanticLabel,
      value: isSpinning
          ? 'Spinning'
          : won == null
          ? null
          : widget.slices[won].label,
      liveRegion: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              top: widget.size * 0.05,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _spin,
                  // The wheel is painted once and only turned.
                  child: RepaintBoundary(
                    child: SizedBox.expand(
                      child: CustomPaint(
                        painter: _WheelPainter(
                          widget.slices,
                          widget.rimColor,
                          style,
                        ),
                      ),
                    ),
                  ),
                  builder: (context, child) =>
                      Transform.rotate(angle: _angle, child: child),
                ),
              ),
            ),
            Positioned.fill(
              top: widget.size * 0.05,
              child: SpringBuilder(
                value: won == null ? 0 : 1,
                spring: MotionSprings.smooth,
                builder: (context, shown, _) => CustomPaint(
                  painter: _ResultPainter(
                    shown.clamp(0, 1),
                    widget.slices.length,
                    (_to + (won ?? 0) * math.pi * 2 / widget.slices.length) -
                        math.pi / 2,
                    widget.pointerColor,
                    widget.rimColor,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: AnimatedBuilder(
                animation: _spin,
                builder: (context, _) => Transform.rotate(
                  angle: _flick(),
                  alignment: const Alignment(0, -0.6),
                  child: CustomPaint(
                    size: Size(widget.size * 0.1, widget.size * 0.14),
                    painter: _PointerPainter(
                      widget.pointerColor,
                      widget.rimColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The pointer is pushed aside by each peg and snaps back behind it.
  double _flick() {
    if (!_spin.isAnimating || widget.slices.isEmpty) return 0;
    final field = math.pi * 2 / widget.slices.length;
    final into = (_angle % field) / field;
    final push = into > 0.72 ? (into - 0.72) / 0.28 : 0.0;
    final back = into < 0.16 ? 1 - into / 0.16 : 0.0;
    return -0.42 * math.max(push * push, back * back);
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.slices, this.rim, this.style);
  final List<PrizeSlice> slices;
  final Color rim;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    if (slices.isEmpty) return;
    final r = size.shortestSide / 2;
    final field = math.pi * 2 / slices.length;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..drawCircle(Offset.zero, r, Paint()..color = rim);
    final inner = r * 0.92;
    for (final (i, s) in slices.indexed) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: inner),
        -math.pi / 2 + i * field,
        field + 0.002,
        true,
        Paint()..color = s.color,
      );
    }
    for (final (i, s) in slices.indexed) {
      final p = TextPainter(
        text: TextSpan(
          text: s.label,
          style: style.copyWith(
            fontSize: r * 0.125,
            height: 1,
            letterSpacing: 0,
            fontWeight: FontWeight.w800,
            color: s.textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: r * 0.58);
      canvas
        ..save()
        ..rotate(-math.pi / 2 + (i + 0.5) * field)
        ..translate(inner * 0.93 - p.width, -p.height / 2);
      p.paint(canvas, Offset.zero);
      canvas.restore();
      p.dispose();
      canvas.drawCircle(
        Offset.fromDirection(-math.pi / 2 + i * field, r * 0.955),
        r * 0.022,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.slices != slices || old.rim != rim || old.style != style;
}

/// Dims everything but the winning field, and draws the hub.
class _ResultPainter extends CustomPainter {
  _ResultPainter(this.t, this.count, this.start, this.color, this.rim);
  final double t;
  final int count;
  final double start;
  final Color color;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final field = math.pi * 2 / math.max(1, count);
    if (t > 0 && count > 1) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.92),
        start + field,
        math.pi * 2 - field,
        true,
        Paint()..color = Colors.black.withValues(alpha: 0.5 * t),
      );
    }
    canvas
      ..drawCircle(c, r * (0.17 + 0.02 * t), Paint()..color = rim)
      ..drawCircle(c, r * (0.1 + 0.02 * t), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ResultPainter old) =>
      old.t != t || old.start != start || old.count != count;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color, this.edge);
  final Color color;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final shape = Path()
      ..moveTo(w / 2, h)
      ..lineTo(w * 0.08, h * 0.36)
      ..arcToPoint(
        Offset(w * 0.92, h * 0.36),
        radius: Radius.circular(w * 0.45),
      )
      ..close();
    canvas
      ..drawPath(shape, Paint()..color = color)
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..color = edge,
      );
  }

  @override
  bool shouldRepaint(_PointerPainter old) =>
      old.color != color || old.edge != edge;
}
