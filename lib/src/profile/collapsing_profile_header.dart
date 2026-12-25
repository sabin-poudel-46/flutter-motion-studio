import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A sliver profile header that folds into a compact app bar.
///
/// Use it as the first sliver of a [CustomScrollView]. Every value is derived
/// from scroll position, so it tracks the finger exactly and reverses freely.
class CollapsingProfileHeader extends StatelessWidget {
  /// Creates a collapsing header.
  const CollapsingProfileHeader({
    super.key,
    required this.avatar,
    required this.name,
    required this.subtitle,
    required this.cover,
    this.trailing,
    this.expandedHeight = 260,
    this.collapsedHeight = 64,
    this.avatarSize = 96,
    this.collapsedAvatarSize = 38,
    this.backgroundColor,
  });

  /// Profile picture, clipped to a circle.
  final Widget avatar;

  /// Primary line.
  final String name;

  /// Secondary line, faded out while collapsing.
  final String subtitle;

  /// Artwork behind the header. Moves at half speed.
  final Widget cover;

  /// Pinned action at the top right.
  final Widget? trailing;

  /// Height at rest, excluding the status bar.
  final double expandedHeight;

  /// Height when collapsed, excluding the status bar.
  final double collapsedHeight;

  /// Expanded avatar diameter.
  final double avatarSize;

  /// Collapsed avatar diameter.
  final double collapsedAvatarSize;

  /// Colour of the body and collapsed bar. Defaults to surface.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
    pinned: true,
    delegate: _HeaderDelegate(this, MediaQuery.paddingOf(context).top),
  );
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate(this.config, this.safeTop);

  final CollapsingProfileHeader config;
  final double safeTop;

  @override
  double get maxExtent => config.expandedHeight + safeTop;

  @override
  double get minExtent => config.collapsedHeight + safeTop;

  @override
  bool shouldRebuild(_HeaderDelegate old) =>
      old.config != config || old.safeTop != safeTop;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final scheme = Theme.of(context).colorScheme;
    final surface = config.backgroundColor ?? scheme.surface;
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final move = Curves.easeInOutSine.transform(t);
    // First everything slides aside, then the name rises next to the avatar.
    // In that order the two never cross.
    final aside = const Interval(
      0,
      0.6,
      curve: Curves.easeInOutSine,
    ).transform(t);
    final rise = const Interval(
      0.55,
      1,
      curve: Curves.easeInOutSine,
    ).transform(t);
    final height = (maxExtent - shrinkOffset).clamp(minExtent, maxExtent);

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final coverHeight = lerpDouble(
          safeTop + config.expandedHeight * 0.5,
          minExtent,
          t,
        )!;
        final avatar = lerpDouble(
          config.avatarSize,
          config.collapsedAvatarSize,
          move,
        )!;
        final barCenter = safeTop + config.collapsedHeight / 2;
        final avatarCenter = Offset(
          lerpDouble(width / 2, 20 + config.collapsedAvatarSize / 2, aside)!,
          lerpDouble(safeTop + config.expandedHeight * 0.5, barCenter, move)!,
        );
        final nameLeft = lerpDouble(0, 32 + config.collapsedAvatarSize, aside)!;
        final border = lerpDouble(5, 0, t)!;

        return SizedBox(
          height: height,
          child: Material(
            color: surface,
            elevation: overlaps ? 2 * t : 0,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: coverHeight,
                  child: ClipRect(
                    child: OverflowBox(
                      maxHeight: safeTop + config.expandedHeight * 0.5,
                      alignment: Alignment(0, Motion.reduced(context) ? -1 : 0),
                      child: config.cover,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: coverHeight,
                  child: ColoredBox(
                    color: surface.withValues(
                      alpha: const Interval(0.35, 0.95).transform(t),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: Rect.fromCircle(
                    center: avatarCenter,
                    radius: avatar / 2 + border,
                  ),
                  child: Container(
                    padding: EdgeInsets.all(border),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: surface,
                    ),
                    child: ClipOval(child: config.avatar),
                  ),
                ),
                Positioned(
                  left: nameLeft,
                  right: lerpDouble(0, 64, aside),
                  top: lerpDouble(
                    avatarCenter.dy + avatar / 2 + 14,
                    barCenter - 13,
                    rise,
                  ),
                  child: Align(
                    alignment: Alignment.lerp(
                      Alignment.topCenter,
                      Alignment.topLeft,
                      aside,
                    )!,
                    child: Text(
                      config.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: lerpDouble(24, 18, move),
                        height: 1.3,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: avatarCenter.dy + avatar / 2 + 48,
                  child: Opacity(
                    opacity: 1 - const Interval(0, 0.14).transform(t),
                    child: Text(
                      config.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (config.trailing != null)
                  Positioned(
                    right: 8,
                    top: safeTop,
                    height: config.collapsedHeight,
                    child: Center(child: config.trailing),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
