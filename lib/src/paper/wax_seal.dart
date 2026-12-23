import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Wax that pours, spreads and takes the print of a seal. Breaking it splits it
/// in two.
class WaxSeal extends StatefulWidget {
  /// Creates a wax seal.
  const WaxSeal({
    super.key,
    required this.sealed,
    required this.onChanged,
    this.icon = Icons.auto_stories_rounded,
    this.color = const Color(0xFFA32330),
    this.size = 96,
    this.sealDuration = const Duration(milliseconds: 1350),
    this.breakDuration = const Duration(milliseconds: 700),
    this.semanticLabel = 'Wax seal',
  });

  /// Whether the seal is whole.
  final bool sealed;

  /// Called with the opposite state when tapped.
  final ValueChanged<bool> onChanged;

  /// Picture pressed into the wax.
  final IconData icon;

  /// Wax colour.
  final Color color;

  /// Diameter of the wax.
  final double size;

  /// Time to pour and press.
  final Duration sealDuration;

  /// Time to break.
  final Duration breakDuration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<WaxSeal> createState() => _WaxSealState();
}

class _WaxSealState extends State<WaxSeal> with TickerProviderStateMixin {
  late final AnimationController _seal = AnimationController(
    vsync: this,
    duration: widget.sealDuration,
    value: widget.sealed ? 1 : 0,
  );
  late final AnimationController _split = AnimationController(
    vsync: this,
    duration: widget.breakDuration,
    value: widget.sealed ? 0 : 1,
  );

  @override
  void didUpdateWidget(WaxSeal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _seal.duration = widget.sealDuration;
    _split.duration = widget.breakDuration;
    if (oldWidget.sealed == widget.sealed) return;
    if (widget.sealed) {
      _split.value = 0;
      Motion.play(context, _seal);
    } else {
      _seal.stop();
      Motion.play(context, _split);
    }
  }

  @override
  void dispose() {
    _seal.dispose();
    _split.dispose();
    super.dispose();
  }

  static double _part(double t, double a, double b, Curve c) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: widget.sealed,
    label: widget.semanticLabel,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onChanged(!widget.sealed),
      child: SizedBox.square(
        dimension: math.max(48, widget.size * 1.2),
        child: AnimatedBuilder(
          animation: Listenable.merge([_seal, _split]),
          builder: (context, _) {
            final t = _seal.value;
            final split = _split.value;
            if (split == 1 && !widget.sealed) return const SizedBox();
            final pour = _part(t, 0, 0.46, Curves.easeOutCubic);
            final down = _part(t, 0.36, 0.56, Curves.easeInCubic);
            final up = _part(t, 0.7, 1, Curves.easeInCubic);
            final pressed = down == 1 ? 1.0 : 0.0;
            final wax = CustomPaint(
              painter: _WaxPainter(widget.color, pour, pressed),
              child: pressed == 0
                  ? const SizedBox.expand()
                  : Center(
                      child: _Emboss(
                        widget.icon,
                        widget.size * 0.4,
                        widget.color,
                      ),
                    ),
            );
            return Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                if (split == 0)
                  wax
                else
                  for (final side in [-1.0, 1.0])
                    Opacity(
                      opacity: 1 - _part(split, 0.45, 1, Curves.easeIn),
                      child: Transform.translate(
                        offset: Offset(
                          side *
                              (4 + 22 * Curves.easeOutCubic.transform(split)),
                          46 * split * split,
                        ),
                        child: Transform.rotate(
                          angle: side * 0.42 * Curves.easeOut.transform(split),
                          child: ClipPath(clipper: _Crack(side), child: wax),
                        ),
                      ),
                    ),
                if (t > 0.3 && t < 1 && widget.sealed)
                  IgnorePointer(
                    child: _Stamp(
                      lift: down < 1 ? 1 - down : up,
                      size: widget.size,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// An icon that looks pushed into the wax: lit from below, shaded from above.
class _Emboss extends StatelessWidget {
  const _Emboss(this.icon, this.size, this.color);
  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Transform.translate(
        offset: const Offset(0, 1.3),
        child: Icon(
          icon,
          size: size,
          color: Color.lerp(color, Colors.white, 0.38),
        ),
      ),
      Icon(icon, size: size, color: Color.lerp(color, Colors.black, 0.36)),
    ],
  );
}

class _WaxPainter extends CustomPainter {
  _WaxPainter(this.color, this.pour, this.pressed);
  final Color color;
  final double pour;
  final double pressed;

  @override
  void paint(Canvas canvas, Size size) {
    if (pour <= 0) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2.4 * pour * (pressed == 1 ? 1.05 : 1);
    final edge = Path();
    const n = 28;
    Offset at(int k) {
      final a = k / n * 2 * math.pi;
      final wave =
          math.sin(a * 3 + 0.8) * 0.045 +
          math.sin(a * 5 + 2) * 0.035 +
          math.sin(a * 2 - 1) * 0.03;
      return c + Offset(math.cos(a), math.sin(a)) * (r * (1 + wave));
    }

    Offset mid(int k) => (at(k) + at(k + 1)) / 2;
    final start = mid(n - 1);
    edge.moveTo(start.dx, start.dy);
    for (var k = 0; k < n; k++) {
      final to = mid(k);
      edge.quadraticBezierTo(at(k).dx, at(k).dy, to.dx, to.dy);
    }
    edge.close();
    canvas
      ..drawShadow(edge, Colors.black, 3, false)
      ..drawPath(
        edge,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            radius: 1.1,
            colors: [
              Color.lerp(color, Colors.white, 0.34)!,
              color,
              Color.lerp(color, Colors.black, 0.3)!,
            ],
            stops: const [0, 0.42, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    if (pressed == 0) return;
    // The dish the seal left, with its far wall in the light.
    final dish = Rect.fromCircle(center: c, radius: r * 0.74);
    canvas
      ..drawOval(dish, Paint()..color = Color.lerp(color, Colors.black, 0.1)!)
      ..drawOval(
        dish,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(color, Colors.black, 0.45)!,
              Color.lerp(color, Colors.white, 0.4)!,
            ],
          ).createShader(dish),
      );
  }

  @override
  bool shouldRepaint(_WaxPainter old) =>
      old.color != color || old.pour != pour || old.pressed != pressed;
}

/// One side of a jagged break.
class _Crack extends CustomClipper<Path> {
  _Crack(this.side);
  final double side;

  @override
  Path getClip(Size size) {
    const line = [
      (0.56, -0.2),
      (0.56, 0.0),
      (0.47, 0.2),
      (0.55, 0.36),
      (0.44, 0.52),
      (0.53, 0.7),
      (0.46, 0.86),
      (0.5, 1.2),
    ];
    final path = Path()
      ..moveTo(size.width * (side < 0 ? -0.2 : 1.2), size.height * -0.2);
    for (final (x, y) in line) {
      path.lineTo(size.width * x, size.height * y);
    }
    return path
      ..lineTo(size.width * (side < 0 ? -0.2 : 1.2), size.height * 1.2)
      ..close();
  }

  @override
  bool shouldReclip(_Crack old) => old.side != side;
}

/// The brass seal, seen from above.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.lift, required this.size});
  final double lift;
  final double size;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: (1 - (lift - 0.55) / 0.45).clamp(0, 1),
    child: Center(
      child: Transform.translate(
        offset: Offset(size * 0.36, -size * 0.5) * lift,
        child: Transform.scale(
          scale: 1 + 0.6 * lift,
          child: Container(
            width: size * 0.63,
            height: size * 0.63,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.4, -0.45),
                colors: [
                  Color(0xFFF7DC9A),
                  Color(0xFFB98232),
                  Color(0xFF7C5218),
                ],
                stops: [0, 0.55, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.42 - 0.24 * lift),
                  blurRadius: 3 + 14 * lift,
                  offset: Offset(-7, 11) * lift,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
