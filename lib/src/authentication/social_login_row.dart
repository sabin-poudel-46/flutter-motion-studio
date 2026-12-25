import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A provider shown by [SocialLoginRow].
class SocialProvider {
  /// Describes a sign-in provider.
  const SocialProvider({
    required this.name,
    required this.icon,
    required this.color,
    this.foreground = Colors.white,
  });

  /// Provider name, used in the label and for accessibility.
  final String name;

  /// Your copy of the provider's mark.
  final Widget icon;

  /// Fill colour once selected.
  final Color color;

  /// Icon and text colour once selected.
  final Color foreground;
}

/// Provider buttons where the chosen one expands to claim the whole row.
class SocialLoginRow extends StatelessWidget {
  /// Creates a row of providers.
  const SocialLoginRow({
    super.key,
    required this.providers,
    required this.selected,
    required this.onSelected,
    this.labelBuilder = _defaultLabel,
    this.height = 56,
    this.gap = 10,
    this.radius = 16,
    this.duration = const Duration(milliseconds: 520),
    this.curve = MotionCurves.move,
  });

  /// Providers in display order.
  final List<SocialProvider> providers;

  /// Index of the provider being signed into, or null.
  final int? selected;

  /// Called with the tapped index, or null when the open pill is cancelled.
  final ValueChanged<int?> onSelected;

  /// Text shown inside the expanded pill.
  final String Function(SocialProvider provider) labelBuilder;

  /// Button height.
  final double height;

  /// Space between buttons.
  final double gap;

  /// Corner radius.
  final double radius;

  /// Length of the expansion.
  final Duration duration;

  /// Easing of the expansion.
  final Curve curve;

  static String _defaultLabel(SocialProvider p) => 'Continuing with ${p.name}';

  Iterable<(int, SocialProvider)> get _paintOrder => [
    ...providers.indexed.where((e) => e.$1 != selected),
    ...providers.indexed.where((e) => e.$1 == selected),
  ];

  @override
  Widget build(BuildContext context) {
    final time = Motion.duration(context, duration);
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = providers.length;
        final slot = (constraints.maxWidth - gap * (count - 1)) / count;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              // The selected button is painted last so it covers the others.
              for (final (i, provider) in _paintOrder)
                AnimatedPositioned(
                  key: ValueKey(i),
                  duration: time,
                  curve: curve,
                  top: 0,
                  bottom: 0,
                  left: selected == null
                      ? i * (slot + gap)
                      : i < selected!
                      ? 0
                      : i == selected
                      ? 0
                      : constraints.maxWidth - slot,
                  width: selected == i ? constraints.maxWidth : slot,
                  child: _button(
                    context,
                    i,
                    provider,
                    time,
                    constraints.maxWidth,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _button(
    BuildContext context,
    int index,
    SocialProvider provider,
    Duration time,
    double maxWidth,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final active = selected == index;
    final hidden = selected != null && !active;
    final foreground = active ? provider.foreground : scheme.onSurface;
    return AnimatedOpacity(
      duration: time * 0.6,
      opacity: hidden ? 0 : 1,
      child: AnimatedScale(
        duration: time,
        curve: curve,
        scale: hidden ? 0.8 : 1,
        child: Semantics(
          button: true,
          label: active
              ? labelBuilder(provider)
              : 'Continue with ${provider.name}',
          excludeSemantics: true,
          onTap: hidden ? null : () => onSelected(active ? null : index),
          child: GestureDetector(
            onTap: hidden ? null : () => onSelected(active ? null : index),
            child: AnimatedContainer(
              duration: time,
              curve: curve,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: active
                    ? provider.color
                    : scheme.onSurface.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(radius),
              ),
              child: IconTheme.merge(
                data: IconThemeData(color: foreground, size: 26),
                child: OverflowBox(
                  maxWidth: maxWidth,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      provider.icon,
                      MotionSize(
                        duration: time,
                        curve: curve,
                        child: active
                            ? Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: time,
                                  curve: const Interval(0.45, 1),
                                  builder: (context, t, child) =>
                                      Opacity(opacity: t, child: child),
                                  child: Text(
                                    labelBuilder(provider),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: foreground,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(height: 26),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
