import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A closed book that swings open on its spine, a few leaves trailing the
/// cover.
class BookOpen extends StatefulWidget {
  /// Creates a book.
  const BookOpen({
    super.key,
    required this.open,
    required this.cover,
    required this.page,
    this.leftPage,
    this.onTap,
    this.onOpened,
    this.width = 150,
    this.height = 216,
    this.leaves = 3,
    this.thickness = 7,
    this.boardColor = const Color(0xFF4A2A22),
    this.paperColor = const Color(0xFFFBF6EA),
    this.duration = const Duration(milliseconds: 1250),
    this.semanticLabel = 'Book',
  }) : assert(leaves >= 0);

  /// Whether the book is open.
  final bool open;

  /// Front cover.
  final Widget cover;

  /// Right-hand page.
  final Widget page;

  /// Left-hand page. Blank paper if null.
  final Widget? leftPage;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Called when the book lies open.
  final VoidCallback? onOpened;

  /// Width of the closed book. Open, it takes twice this.
  final double width;

  /// Height of the book.
  final double height;

  /// Loose leaves that follow the cover.
  final int leaves;

  /// Thickness of the block of pages.
  final double thickness;

  /// Colour of the boards behind the pages.
  final Color boardColor;

  /// Paper colour.
  final Color paperColor;

  /// Length of the opening. Closing is a little quicker.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<BookOpen> createState() => _BookOpenState();
}

class _BookOpenState extends State<BookOpen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.75,
        value: widget.open ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) Motion.report(widget.onOpened);
      });

  @override
  void didUpdateWidget(BookOpen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _open
      ..duration = widget.duration
      ..reverseDuration = widget.duration * 0.75;
    if (oldWidget.open != widget.open) {
      Motion.drive(context, _open, widget.open ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  /// Turn of the cover (index 0) and of each leaf behind it, from 0 to 1.
  double _turn(int index) {
    final lag = 0.09 * index;
    final room = 0.09 * widget.leaves;
    return Interval(
      lag,
      1 - room + lag,
      curve: Curves.easeInOutCubic,
    ).transform(_open.value);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = widget.height;
    final block = widget.thickness;
    final paper = RepaintBoundary(
      child: _Leaf(color: widget.paperColor, child: widget.page),
    );
    final left = _Leaf(
      color: widget.paperColor,
      mirrored: true,
      child: widget.leftPage,
    );
    return Semantics(
      button: widget.onTap != null,
      expanded: widget.open,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          width: w * 2 + block,
          height: h + block,
          child: AnimatedBuilder(
            animation: _open,
            builder: (context, _) {
              final t = _open.value;
              // Slides aside so the closed book is centred and so is the spread.
              final shift = -w / 2 * (1 - Curves.easeInOutCubic.transform(t));
              final turning = <(int, double)>[
                for (var i = 0; i <= widget.leaves; i++) (i, _turn(i)),
              ];
              return Transform.translate(
                offset: Offset(shift, 0),
                child: Stack(
                  children: [
                    Positioned(
                      left: w,
                      top: 0,
                      child: CustomPaint(
                        size: Size(w + block, h + block),
                        painter: _BlockPainter(
                          widget.boardColor,
                          widget.paperColor,
                          block,
                        ),
                      ),
                    ),
                    Positioned(
                      left: w,
                      width: w,
                      height: h,
                      child: ExcludeSemantics(
                        excluding: !widget.open,
                        child: paper,
                      ),
                    ),
                    // Already past upright: the cover lies lowest.
                    for (final (i, turn) in turning)
                      if (turn > 0.5) _sheet(i, turn, left),
                    // Still on the right: the cover lies on top.
                    for (final (i, turn) in turning.reversed)
                      if (turn <= 0.5) _sheet(i, turn, left),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _sheet(int index, double turn, Widget left) {
    final w = widget.width;
    final angle = turn * math.pi;
    final over = turn > 0.5;
    final last = index == widget.leaves;
    final Widget face;
    if (!over) {
      face = index == 0
          ? widget.cover
          : ColoredBox(
              color: widget.paperColor,
              child: const SizedBox.expand(),
            );
    } else {
      // Mirrored back, because it is seen from behind.
      face = Transform.flip(
        flipX: true,
        child: index == 0
            ? ColoredBox(
                color: widget.boardColor,
                child: const SizedBox.expand(),
              )
            // A rim of the cover shows around the paper, as on the other side.
            : Padding(
                padding: EdgeInsets.only(
                  left: widget.thickness * 0.4,
                  bottom: widget.thickness * 0.4,
                ),
                child: last
                    ? ExcludeSemantics(excluding: !widget.open, child: left)
                    : ColoredBox(
                        color: widget.paperColor,
                        child: const SizedBox.expand(),
                      ),
              ),
      );
    }
    return Positioned(
      left: w,
      width: w,
      height: widget.height,
      child: Transform(
        alignment: Alignment.centerLeft,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0011)
          ..rotateY(-angle),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            // Darkest when edge on to the light.
            color: Colors.black.withValues(
              alpha: 0.26 * math.sin(angle) * (over ? 0.7 : 1),
            ),
          ),
          child: face,
        ),
      ),
    );
  }
}

/// Paper with the shade a binding leaves along the gutter.
class _Leaf extends StatelessWidget {
  const _Leaf({required this.color, this.child, this.mirrored = false});
  final Color color;
  final Widget? child;
  final bool mirrored;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: color),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: mirrored ? Alignment.centerRight : Alignment.centerLeft,
          end: mirrored ? Alignment.centerLeft : Alignment.centerRight,
          colors: const [
            Color(0x3D2B1608),
            Color(0x0F2B1608),
            Color(0x002B1608),
          ],
          stops: const [0, 0.09, 0.2],
        ),
      ),
      child: SizedBox.expand(child: child),
    ),
  );
}

class _BlockPainter extends CustomPainter {
  _BlockPainter(this.board, this.paper, this.block);
  final Color board;
  final Color paper;
  final double block;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Offset.zero & size;
    canvas
      ..drawShadow(Path()..addRect(body), const Color(0xFF000000), 9, false)
      ..drawRRect(
        RRect.fromRectAndCorners(
          body,
          topRight: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        ),
        Paint()..color = board,
      );
    // Edges of the leaves, stepping down and to the right.
    final n = math.max(1, (block / 2).floor());
    for (var i = n; i >= 1; i--) {
      final d = (block - 2.5) * i / n;
      canvas.drawRect(
        Rect.fromLTRB(0, d, size.width - block + d, size.height - block + d),
        Paint()
          ..color = Color.lerp(paper, Colors.black, i.isOdd ? 0.16 : 0.07)!,
      );
    }
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.board != board || old.paper != paper || old.block != block;
}
