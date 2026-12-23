import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A card of days, stamped one at a time by hand: down, a thud, and away.
class StampCard extends StatefulWidget {
  /// Creates a stamp card.
  const StampCard({
    super.key,
    required this.slots,
    required this.stamped,
    this.labels,
    this.columns = 5,
    this.stampSize = 50,
    this.inkColor = const Color(0xFFB03A2E),
    this.cardColor = const Color(0xFFFFF9EA),
    this.lineColor = const Color(0x33402B12),
    this.icon = Icons.auto_stories_rounded,
    this.duration = const Duration(milliseconds: 760),
    this.onComplete,
    this.semanticLabel = 'Stamp card',
  }) : assert(slots > 0 && columns > 0);

  /// Number of places on the card.
  final int slots;

  /// Places that are stamped.
  final int stamped;

  /// Text in the empty places. Defaults to numbers.
  final List<String>? labels;

  /// Places per row.
  final int columns;

  /// Size of a place.
  final double stampSize;

  /// Ink colour.
  final Color inkColor;

  /// Card colour.
  final Color cardColor;

  /// Colour of the empty places.
  final Color lineColor;

  /// Picture on the stamp.
  final IconData icon;

  /// Length of one stamping.
  final Duration duration;

  /// Called when the last place has been stamped.
  final VoidCallback? onComplete;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<StampCard> createState() => _StampCardState();
}

class _StampCardState extends State<StampCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press =
      AnimationController(vsync: this, duration: widget.duration, value: 1)
        ..addStatusListener((s) {
          if (s.isCompleted && widget.stamped >= widget.slots) {
            Motion.report(widget.onComplete);
          }
        });

  @override
  void didUpdateWidget(StampCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _press.duration = widget.duration;
    if (widget.stamped > oldWidget.stamped) {
      Motion.play(context, _press);
    } else if (widget.stamped < oldWidget.stamped) {
      _press.value = 1;
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.stamped.clamp(0, widget.slots);
    const pad = 16.0;
    const gap = 8.0;
    final size = widget.stampSize;
    final rows = (widget.slots / widget.columns).ceil();
    return Semantics(
      label: '${widget.semanticLabel}, $n of ${widget.slots}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _press,
        builder: (context, _) {
          final t = _press.value;
          final down = Curves.easeInCubic.transform((t / 0.34).clamp(0, 1));
          final up = Curves.easeOutCubic.transform(
            ((t - 0.46) / 0.54).clamp(0, 1),
          );
          // The card gives a little under the thud, tilting to that side.
          final thud = t <= 0.34
              ? 0.0
              : math.exp(-(t - 0.34) * 11) * math.cos((t - 0.34) * 26);
          final at = n - 1;
          final col = at < 0 ? 0 : at % widget.columns;
          final row = at < 0 ? 0 : at ~/ widget.columns;
          final side = widget.columns < 2
              ? 0.0
              : col / (widget.columns - 1) * 2 - 1;
          Offset place(int i) => Offset(
            pad + (i % widget.columns) * (size + gap),
            pad + (i ~/ widget.columns) * (size + gap),
          );
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateZ(side * thud * 0.012)
              ..scaleByDouble(1 - thud * 0.012, 1 - thud * 0.012, 1, 1),
            child: SizedBox(
              width: pad * 2 + widget.columns * (size + gap) - gap,
              height: pad * 2 + rows * (size + gap) - gap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.cardColor,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x29000000),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < widget.slots; i++)
                    Positioned(
                      left: place(i).dx,
                      top: place(i).dy,
                      width: size,
                      height: size,
                      child: i < n && (i != at || t > 0.34)
                          ? _print(i, i == at ? t : 1)
                          : _empty(i),
                    ),
                  if (at >= 0 && t < 1)
                    Positioned(
                      left: pad + col * (size + gap),
                      top: pad + row * (size + gap),
                      width: size,
                      height: size,
                      child: IgnorePointer(
                        child: _Tool(
                          // From above and to the right, where a hand would be.
                          lift: t < 0.46 ? 1 - down : up,
                          color: widget.inkColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _empty(int i) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: widget.lineColor, width: 1.5),
    ),
    child: Center(
      child: Text(
        widget.labels?[i] ?? '${i + 1}',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: widget.stampSize * 0.3,
          height: 1,
          fontWeight: FontWeight.w600,
          color: widget.lineColor.withValues(alpha: 0.62),
        ),
      ),
    ),
  );

  Widget _print(int i, double t) {
    // Wet ink is darker, then dries.
    final wet = 1 - ((t - 0.34) / 0.66).clamp(0.0, 1.0);
    // No two stamps land at the same angle.
    final angle = math.sin(i * 12.9898 + 3.1) * 0.3;
    return Transform.rotate(
      angle: angle,
      child: CustomPaint(
        painter: _PrintPainter(
          Color.lerp(widget.inkColor, Colors.black, wet * 0.3)!,
          i,
        ),
        child: Icon(
          widget.icon,
          size: widget.stampSize * 0.48,
          color: Color.lerp(widget.inkColor, Colors.black, wet * 0.3),
        ),
      ),
    );
  }
}

class _PrintPainter extends CustomPainter {
  _PrintPainter(this.color, this.seed);
  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final random = math.Random(seed * 31 + 7);
    // Rings with small gaps, where the rubber missed the paper.
    for (final (radius, wide, parts) in [(r, 2.6, 9), (r * 0.84, 1.1, 5)]) {
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = wide
        ..strokeCap = StrokeCap.round
        ..color = color;
      var a = random.nextDouble() * math.pi * 2;
      for (var i = 0; i < parts; i++) {
        final each = math.pi * 2 / parts;
        final gap = 0.04 + random.nextDouble() * 0.12;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: radius),
          a,
          each - gap,
          false,
          pen,
        );
        a += each;
      }
    }
  }

  @override
  bool shouldRepaint(_PrintPainter old) =>
      old.color != color || old.seed != seed;
}

/// The stamp itself, seen from above.
class _Tool extends StatelessWidget {
  const _Tool({required this.lift, required this.color});
  final double lift;
  final Color color;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: (1 - (lift - 0.6) / 0.4).clamp(0, 1),
    child: Transform.translate(
      offset: Offset(34, -46) * lift,
      child: Transform.scale(
        scale: 1.02 + 0.75 * lift,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-0.35, -0.4),
              colors: [Color(0xFF9A6A43), Color(0xFF5B3A22)],
            ),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.4 - 0.22 * lift),
                blurRadius: 3 + 14 * lift,
                offset: Offset(-6, 9) * lift,
              ),
            ],
          ),
          child: const FractionallySizedBox(
            widthFactor: 0.46,
            heightFactor: 0.46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.35, -0.4),
                  colors: [Color(0xFFD9A878), Color(0xFF80532F)],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
