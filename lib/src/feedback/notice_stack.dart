import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Updates that belong together, kept as a short stack until you want to see
/// them all.
class NoticeStack extends StatelessWidget {
  /// Creates a stack of notices.
  const NoticeStack({
    super.key,
    required this.notices,
    required this.open,
    required this.onOpenChanged,
    this.itemHeight = 72,
    this.gap = 8,
    this.peek = 9,
    this.visible = 3,
    this.radius = 18,
    this.color,
    this.spring,
    this.semanticLabel = 'notices',
  }) : assert(visible > 0);

  /// Notices, newest first.
  final List<Widget> notices;

  /// Whether all of them are on show.
  final bool open;

  /// Called with the opposite of [open] when tapped.
  final ValueChanged<bool> onOpenChanged;

  /// Height of a notice at normal text size. It grows with larger text.
  final double itemHeight;

  /// Space between open notices.
  final double gap;

  /// How much of each notice shows below the one in front.
  final double peek;

  /// Notices that can be seen in the closed stack.
  final int visible;

  /// Corner radius.
  final double radius;

  /// Notice colour. Defaults to surface.
  final Color? color;

  /// Spring to use. Defaults to [MotionSprings.snappy].
  final SpringDescription? spring;

  /// Noun read out after the number of notices.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = notices.length;
    final h =
        itemHeight *
        math.max(1, MediaQuery.textScalerOf(context).scale(14) / 14);
    final behind = math.min(n, visible) - 1;
    final closed = n == 0 ? 0.0 : h + math.max(0, behind) * peek;
    final full = n == 0 ? 0.0 : n * (h + gap) - gap;
    final base = color ?? scheme.surface;
    return Semantics(
      container: true,
      button: n > 1,
      expanded: open,
      label: '$n $semanticLabel',
      onTap: n > 1 ? () => onOpenChanged(!open) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: n > 1 ? () => onOpenChanged(!open) : null,
        child: SpringBuilder(
          value: open ? full : closed,
          spring: MotionSprings.smooth,
          builder: (context, height, child) =>
              SizedBox(height: math.max(0, height), child: child),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = n - 1; i >= 0; i--)
                SpringBuilder(
                  value: open ? 1 : 0,
                  // The ones at the back have further to go and follow later.
                  spring:
                      spring ??
                      SpringDescription.withDurationAndBounce(
                        duration: Duration(
                          milliseconds: 340 + 45 * math.min(i, 6),
                        ),
                        bounce: 0.14,
                      ),
                  builder: (context, t, child) {
                    final depth = math.min(i, behind).toDouble();
                    final y = depth * peek * (1 - t) + i * (h + gap) * t;
                    final shown = i <= behind ? 1.0 : (t * 2).clamp(0.0, 1.0);
                    return Positioned(
                      top: y,
                      left: 0,
                      right: 0,
                      height: h,
                      child: Opacity(
                        opacity: shown,
                        child: Transform.scale(
                          scale: 1 - 0.055 * depth * (1 - t),
                          alignment: Alignment.bottomCenter,
                          child: Material(
                            color: Color.alphaBlend(
                              scheme.onSurface.withValues(
                                alpha: (0.07 * depth * (1 - t)).clamp(0, 1),
                              ),
                              base,
                            ),
                            elevation: 1.5,
                            shadowColor: const Color(0x66000000),
                            borderRadius: BorderRadius.circular(radius),
                            clipBehavior: Clip.antiAlias,
                            child: Opacity(
                              opacity: i == 0 ? 1 : t.clamp(0, 1),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: ExcludeSemantics(
                    excluding: i > 0 && !open,
                    child: notices[i],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
