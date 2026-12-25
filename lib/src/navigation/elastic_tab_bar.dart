import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Tab bar whose indicator snaps across like elastic.
///
/// Reads [TabController.animation] directly, so it stays glued to a
/// [TabBarView] during a swipe as well as during a tap.
class ElasticTabBar extends StatelessWidget {
  /// Creates an elastic tab bar.
  const ElasticTabBar({
    super.key,
    required this.controller,
    required this.tabs,
    this.height = 48,
    this.indicatorHeight = 4,
    this.indicatorColor,
    this.selectedColor,
    this.unselectedColor,
    this.tension = 0.55,
    this.fontSize = 15.5,
  });

  /// Controller shared with a [TabBarView].
  final TabController controller;

  /// Tab names.
  final List<String> tabs;

  /// Bar height.
  final double height;

  /// Indicator thickness.
  final double indicatorHeight;

  /// Indicator colour. Defaults to primary.
  final Color? indicatorColor;

  /// Selected label colour.
  final Color? selectedColor;

  /// Unselected label colour.
  final Color? unselectedColor;

  /// 0 slides rigidly, 1 stretches across both tabs before letting go.
  final double tension;

  /// Label size.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = selectedColor ?? scheme.onSurface;
    final off = unselectedColor ?? scheme.onSurfaceVariant;
    final animation = controller.animation!;
    final style = DefaultTextStyle.of(context).style
        .copyWith(fontSize: fontSize, fontWeight: FontWeight.w600);
    final scaler = MediaQuery.textScalerOf(context);
    final widths = [
      for (final tab in tabs)
        () {
          final p = TextPainter(
            text: TextSpan(text: tab, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          final w = p.width;
          p.dispose();
          return w;
        }(),
    ];

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / tabs.length;
          (double, double) edges(int i) {
            final w = widths[i].clamp(0.0, slot);
            final left = slot * i + (slot - w) / 2;
            return (left, left + w);
          }

          return AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final page = animation.value.clamp(0.0, tabs.length - 1.0);
              final low = page.floor();
              final high = (low + 1).clamp(0, tabs.length - 1);
              final f = page - low;
              // The right edge leaves early, the left edge arrives late.
              final pull = Motion.reduced(context) ? 0.0 : tension * 0.8;
              final lead = Interval(0, 1 - pull, curve: Curves.easeOut);
              final trail = Interval(pull, 1, curve: Curves.easeIn);
              final (l0, r0) = edges(low);
              final (l1, r1) = edges(high);
              final left = l0 + (l1 - l0) * trail.transform(f);
              final right = r0 + (r1 - r0) * lead.transform(f);
              final stretch =
                  (right - left) / ((r0 - l0) * (1 - f) + (r1 - l1) * f);
              final thickness = indicatorHeight / (0.6 + 0.4 * stretch);
              return Stack(
                children: [
                  Row(
                    children: [
                      for (final (i, tab) in tabs.indexed)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: controller.index == i,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => controller.animateTo(
                                i,
                                duration: Motion.duration(
                                  context,
                                  const Duration(milliseconds: 420),
                                ),
                                curve: Curves.easeInOutCubic,
                              ),
                              child: Center(
                                child: Text(
                                  tab,
                                  maxLines: 1,
                                  overflow: TextOverflow.fade,
                                  softWrap: false,
                                  style: style.copyWith(
                                    color: Color.lerp(
                                      off,
                                      on,
                                      (1 - (page - i).abs()).clamp(0, 1),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    left: left,
                    width: right - left,
                    bottom: 2 + (indicatorHeight - thickness) / 2,
                    height: thickness,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: indicatorColor ?? scheme.primary,
                        borderRadius: BorderRadius.circular(indicatorHeight),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
