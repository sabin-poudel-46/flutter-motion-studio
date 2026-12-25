import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One share of a [BudgetSplit].
class BudgetShare {
  /// Creates a share.
  const BudgetShare(this.label, this.amount, this.color);

  /// Category name.
  final String label;

  /// Amount spent.
  final double amount;

  /// Segment colour.
  final Color color;
}

/// A single stacked bar that comes apart into a comparison.
///
/// The same segments are used in both views, so it stays obvious which part of
/// the total each row came from.
class BudgetSplit extends StatelessWidget {
  /// Creates a budget bar.
  const BudgetSplit({
    super.key,
    required this.shares,
    required this.expanded,
    this.onTap,
    this.format,
    this.barHeight = 34,
    this.rowHeight = 50,
    this.rowBarHeight = 12,
    this.duration = const Duration(milliseconds: 900),
    this.curve = MotionCurves.move,
    this.semanticLabel = 'Spending',
  });

  /// Shares in display order.
  final List<BudgetShare> shares;

  /// Whether the bar is split into rows.
  final bool expanded;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Formats an amount. Defaults to whole dollars.
  final String Function(double amount)? format;

  /// Height of the combined bar.
  final double barHeight;

  /// Height of each row when split.
  final double rowHeight;

  /// Bar thickness when split.
  final double rowBarHeight;

  /// Length of the change, including the stagger.
  final Duration duration;

  /// Easing of each segment.
  final Curve curve;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final write = format ?? (double v) => '\$${v.round()}';
    final total = shares.fold(0.0, (sum, s) => sum + s.amount);
    final most = shares.fold(1e-9, (m, s) => math.max(m, s.amount));
    final n = shares.length;
    return Semantics(
      button: onTap != null,
      expanded: expanded,
      label: semanticLabel,
      value: [for (final s in shares) '${s.label} ${write(s.amount)}']
          .join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: expanded ? 1 : 0),
          duration: Motion.duration(context, duration),
          builder: (context, t, _) => LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              final height = lerpDouble(
                math.max(44, barHeight),
                rowHeight * n,
                // Room is made before the rows need it.
                const Interval(
                  0,
                  0.5,
                  curve: Curves.easeInOutCubic,
                ).transform(t),
              )!;
              var before = 0.0;
              final children = <Widget>[];
              for (final (i, share) in shares.indexed) {
                // Bottom rows leave first so nothing passes through another.
                final start = n < 2 ? 0.0 : 0.35 * (n - 1 - i) / (n - 1);
                final p = Interval(
                  start,
                  start + 0.65,
                  curve: curve,
                ).transform(t);
                final part = total <= 0 ? 0.0 : share.amount / total;
                final joined = Rect.fromLTWH(
                  width * before,
                  (math.max(44, barHeight) - barHeight) / 2,
                  width * part,
                  barHeight,
                );
                before += part;
                final row = Rect.fromLTWH(
                  0,
                  rowHeight * i + rowHeight - rowBarHeight - 6,
                  math.max(rowBarHeight, width * share.amount / most),
                  rowBarHeight,
                );
                final rect = Rect.lerp(joined, row, p)!;
                Radius corner(bool outer) => Radius.circular(
                  lerpDouble(outer ? 12 : 2, rowBarHeight / 2, p)!,
                );
                children.add(
                  Positioned.fromRect(
                    rect: rect,
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i == n - 1 ? 0 : 2 * (1 - p),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: share.color,
                          borderRadius: BorderRadius.horizontal(
                            left: corner(i == 0),
                            right: corner(i == n - 1),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                final text = const Interval(0.84, 1).transform(p);
                if (text > 0) {
                  children.add(
                    Positioned(
                      left: 0,
                      right: 0,
                      top: rowHeight * i,
                      height: rowHeight - rowBarHeight - 8,
                      child: Opacity(
                        opacity: text,
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - text)),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: width,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        share.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          height: 1.4,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      write(share.amount),
                                      style: TextStyle(
                                        fontSize: 15,
                                        height: 1.4,
                                        fontWeight: FontWeight.w700,
                                        color: scheme.onSurface,
                                      ),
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
              return SizedBox(
                height: height,
                width: width,
                child: Stack(clipBehavior: Clip.none, children: children),
              );
            },
          ),
        ),
      ),
    );
  }
}
