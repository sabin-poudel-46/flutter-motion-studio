import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A pile of covers that opens like a hand of cards.
class CoverFan extends StatelessWidget {
  /// Creates a fan of covers.
  const CoverFan({
    super.key,
    required this.covers,
    required this.open,
    this.onTap,
    this.onCoverTap,
    this.coverSize = const Size(92, 134),
    this.spread = 13,
    this.mess = 3.5,
    this.spring,
    this.semanticLabel = 'Collection',
  });

  /// Covers, back to front.
  final List<Widget> covers;

  /// Whether the pile is fanned out.
  final bool open;

  /// Called when the closed pile, or the space around the fan, is tapped.
  final VoidCallback? onTap;

  /// Called with the index of a cover tapped while open.
  final ValueChanged<int>? onCoverTap;

  /// Size of each cover.
  final Size coverSize;

  /// Angle between neighbours when open, in degrees.
  final double spread;

  /// How untidy the closed pile is, in degrees.
  final double mess;

  /// Spring to use. Defaults to [MotionSprings.bouncy].
  final SpringDescription? spring;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final n = covers.length;
    final w = coverSize.width;
    final h = coverSize.height;
    // The covers turn about a point below themselves, as cards do in a hand.
    final reach = h * 1.55;
    final widest = (n - 1) / 2 * spread * math.pi / 180;
    final half = math.sin(widest) * reach + w / 2 * math.cos(widest);
    final drop = reach * (1 - math.cos(widest)) + w / 2 * math.sin(widest);
    return Semantics(
      container: true,
      button: onTap != null,
      expanded: open,
      label: semanticLabel,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: SizedBox(
          width: math.max(w, half * 2) + 16,
          height: h + drop + 16,
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              for (final (i, cover) in covers.indexed)
                Positioned(
                  top: 8,
                  width: w,
                  height: h,
                  child: SpringBuilder(
                    value: open ? 1 : 0,
                    spring: spring ?? MotionSprings.bouncy,
                    builder: (context, t, child) {
                      final place = i - (n - 1) / 2;
                      // Front cover square, the rest a little askew.
                      final lean = i == n - 1
                          ? 0.0
                          : mess * (i.isEven ? -1 : 1) * (1 + (n - i) * 0.25);
                      final angle =
                          (lean * (1 - t) + place * spread * t) * math.pi / 180;
                      return Transform.rotate(
                        angle: angle,
                        origin: Offset(0, (reach - h / 2) * t),
                        child: child,
                      );
                    },
                    child: Semantics(
                      button: open && onCoverTap != null,
                      excludeSemantics: !open,
                      child: GestureDetector(
                        onTap: open && onCoverTap != null
                            ? () => onCoverTap!(i)
                            : null,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x38000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: RepaintBoundary(child: cover),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
