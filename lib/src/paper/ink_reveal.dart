import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Uncovers its child the way ink soaks into paper: from a few drops, with
/// uneven edges, until they meet.
class InkReveal extends StatelessWidget {
  /// Creates an ink reveal.
  const InkReveal({
    super.key,
    required this.visible,
    required this.child,
    this.drops = 7,
    this.roughness = 0.14,
    this.seed = 3,
    this.duration = const Duration(milliseconds: 1600),
    this.onRevealed,
  }) : assert(drops > 0);

  /// Whether the child is uncovered.
  final bool visible;

  /// What appears.
  final Widget child;

  /// Number of drops.
  final int drops;

  /// Unevenness of the edges, from 0 upwards.
  final double roughness;

  /// Decides where the drops fall. The same seed always looks the same.
  final int seed;

  /// Time to cover everything. Drying up is quicker.
  final Duration duration;

  /// Called when all of it can be seen.
  final VoidCallback? onRevealed;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: visible ? 1 : 0),
    duration: Motion.duration(context, visible ? duration : duration * 0.5),
    onEnd: () {
      if (visible) Motion.report(onRevealed);
    },
    builder: (context, t, child) => ClipPath(
      clipper: _InkClipper(t, drops, roughness, seed),
      clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
      child: child,
    ),
    child: ExcludeSemantics(
      excluding: !visible,
      child: IgnorePointer(
        ignoring: !visible,
        child: RepaintBoundary(child: child),
      ),
    ),
  );
}

class _InkClipper extends CustomClipper<Path> {
  _InkClipper(this.t, this.drops, this.rough, this.seed);
  final double t;
  final int drops;
  final double rough;
  final int seed;

  @override
  Path getClip(Size size) {
    if (t <= 0) return Path();
    if (t >= 1) return Path()..addRect(Offset.zero & size);
    final random = math.Random(seed);
    final far = Offset(size.width, size.height).distance;
    final path = Path();
    for (var i = 0; i < drops; i++) {
      // The first lands in the middle, the rest around it on a loose spiral.
      final a = i * 2.399963 + random.nextDouble() * 0.6;
      final d = math.sqrt(i / drops) * 0.46;
      final c = Offset(
        size.width * (0.5 + math.cos(a) * d),
        size.height * (0.5 + math.sin(a) * d),
      );
      final wait = i == 0 ? 0.0 : 0.06 + 0.3 * random.nextDouble();
      final own = ((t - wait) / (1 - wait)).clamp(0.0, 1.0);
      final turn = random.nextDouble() * 6.28;
      if (own <= 0) continue;
      // Quick at first, slower as the paper drinks, then together to the end.
      final soak =
          0.34 * Curves.easeOutQuart.transform(own) + 0.66 * own * own * own;
      _blob(path, c, far * soak * (i == 0 ? 0.92 : 0.72), turn);
    }
    return path;
  }

  void _blob(Path path, Offset c, double r, double turn) {
    const n = 26;
    final points = [
      for (var k = 0; k < n; k++)
        () {
          final a = k / n * 2 * math.pi;
          final wave =
              math.sin(a * 3 + turn) * 0.5 +
              math.sin(a * 5 - turn * 2) * 0.32 +
              math.sin(a * 11 + turn * 3) * 0.18;
          return c +
              Offset(math.cos(a), math.sin(a)) * (r * (1 + rough * wave));
        }(),
    ];
    Offset mid(int k) => (points[k % n] + points[(k + 1) % n]) / 2;
    final start = mid(n - 1);
    path.moveTo(start.dx, start.dy);
    for (var k = 0; k < n; k++) {
      final to = mid(k);
      path.quadraticBezierTo(points[k].dx, points[k].dy, to.dx, to.dy);
    }
    path.close();
  }

  @override
  bool shouldReclip(_InkClipper old) =>
      old.t != t ||
      old.drops != drops ||
      old.rough != rough ||
      old.seed != seed;
}
