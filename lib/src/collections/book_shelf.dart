import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One book on a [BookShelf].
class ShelfBook {
  /// Creates a book.
  const ShelfBook({
    required this.title,
    required this.cover,
    required this.color,
    this.textColor = Colors.white,
    this.thickness = 46,
    this.height = 180,
  });

  /// Printed on the spine.
  final String title;

  /// Front cover.
  final Widget cover;

  /// Spine colour.
  final Color color;

  /// Spine text colour.
  final Color textColor;

  /// Width of the spine. Keep it at 44 or more so it is easy to touch.
  final double thickness;

  /// Height of the book.
  final double height;
}

/// Books standing spine out. The chosen one turns to face you while its
/// neighbours make room.
class BookShelf extends StatelessWidget {
  /// Creates a shelf.
  const BookShelf({
    super.key,
    required this.books,
    required this.selected,
    required this.onSelected,
    this.coverRatio = 0.68,
    this.lift = 10,
    this.boardColor,
    this.titleStyle,
    this.spring,
  });

  /// Books from left to right.
  final List<ShelfBook> books;

  /// The book facing out, or null.
  final int? selected;

  /// Called with the tapped book, or null when the chosen one is put back.
  final ValueChanged<int?> onSelected;

  /// Width of a cover as a share of its height.
  final double coverRatio;

  /// How far the chosen book rises.
  final double lift;

  /// Shelf colour.
  final Color? boardColor;

  /// Style of the titles.
  final TextStyle? titleStyle;

  /// Spring to use. Defaults to [MotionSprings.smooth].
  final SpringDescription? spring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tallest = books.fold(0.0, (m, b) => math.max(m, b.height));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: tallest + lift + 6,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, book) in books.indexed)
                  _Book(
                    book: book,
                    out: i == selected,
                    onTap: () => onSelected(i == selected ? null : i),
                    coverWidth: book.height * coverRatio,
                    lift: lift,
                    style: titleStyle,
                    spring: spring ?? MotionSprings.smooth,
                  ),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: boardColor ?? scheme.onSurface.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(3),
          ),
          child: const SizedBox(height: 9),
        ),
      ],
    );
  }
}

class _Book extends StatelessWidget {
  const _Book({
    required this.book,
    required this.out,
    required this.onTap,
    required this.coverWidth,
    required this.lift,
    required this.style,
    required this.spring,
  });

  final ShelfBook book;
  final bool out;
  final VoidCallback onTap;
  final double coverWidth;
  final double lift;
  final TextStyle? style;
  final SpringDescription spring;

  @override
  Widget build(BuildContext context) {
    final spine = SizedBox(
      width: book.thickness,
      height: book.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: book.color,
          borderRadius: BorderRadius.circular(2),
        ),
        child: DecoratedBox(
          // Rounded back of the binding.
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0x47000000),
                Color(0x1FFFFFFF),
                Color(0x00000000),
                Color(0x42000000),
              ],
              stops: [0, 0.28, 0.6, 1],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: RotatedBox(
              quarterTurns: 1,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    book.title,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: book.textColor,
                    ).merge(style),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final cover = SizedBox(
      width: coverWidth,
      height: book.height,
      child: RepaintBoundary(child: book.cover),
    );
    return Semantics(
      button: true,
      selected: out,
      label: book.title,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SpringBuilder(
          value: out ? 1 : 0,
          spring: spring,
          builder: (context, t, _) {
            // A quarter turn, seen from straight ahead: as the spine narrows
            // the cover widens, and the two always share an edge.
            final a = t.clamp(0.0, 1.0) * math.pi / 2;
            final back = math.cos(a);
            final front = math.sin(a);
            return Padding(
              padding: EdgeInsets.only(
                left: 1 + 5 * front,
                right: 1 + 5 * front,
                bottom: math.max(
                  0,
                  lift * math.sin(t.clamp(0.0, 1.0) * math.pi),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (back > 0.002)
                    _squeeze(spine, back, book.thickness, front * 0.45),
                  if (front > 0.002)
                    _squeeze(cover, front, coverWidth, back * 0.4),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _squeeze(Widget child, double by, double width, double shade) =>
      SizedBox(
        width: width * by,
        height: book.height,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: width,
          maxWidth: width,
          child: Transform(
            transform: Matrix4.diagonal3Values(by, 1, 1),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: shade),
              ),
              child: child,
            ),
          ),
        ),
      );
}
