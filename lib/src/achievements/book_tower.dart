import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// One finished book on a [BookTower].
class TowerBook {
  /// Creates a book lying on its side.
  const TowerBook(
    this.title,
    this.color, {
    this.textColor = Colors.white,
    this.thickness = 30,
    this.length = 190,
  });

  /// Printed on the spine.
  final String title;

  /// Cover colour.
  final Color color;

  /// Title colour.
  final Color textColor;

  /// Height of the book as it lies.
  final double thickness;

  /// Length of the spine.
  final double length;
}

/// Everything you have finished, in one wobbly pile. A new book drops on top
/// and the pile feels it.
class BookTower extends StatefulWidget {
  /// Creates a pile of books.
  const BookTower({
    super.key,
    required this.books,
    this.height = 290,
    this.width = 250,
    this.duration = const Duration(milliseconds: 1150),
    this.wobble = 1,
    this.titleStyle,
    this.onLanded,
    this.semanticLabel = 'Finished books',
  });

  /// Books, first at the bottom.
  final List<TowerBook> books;

  /// Room for the pile. A taller pile is shown from further away.
  final double height;

  /// Width of the area.
  final double width;

  /// Time from the drop until the pile is still.
  final Duration duration;

  /// Strength of the wobble.
  final double wobble;

  /// Title style.
  final TextStyle? titleStyle;

  /// Called when the pile has come to rest under a new book.
  final VoidCallback? onLanded;

  /// Accessibility label. The number of books is added to it.
  final String semanticLabel;

  @override
  State<BookTower> createState() => _BookTowerState();
}

class _BookTowerState extends State<BookTower>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drop =
      AnimationController(vsync: this, duration: widget.duration, value: 1)
        ..addStatusListener((s) {
          if (s.isCompleted && _landing) {
            _landing = false;
            Motion.report(widget.onLanded);
          }
        });

  bool _landing = false;

  static const _hit = 0.36;

  @override
  void didUpdateWidget(BookTower oldWidget) {
    super.didUpdateWidget(oldWidget);
    _drop.duration = widget.duration;
    if (widget.books.length > oldWidget.books.length) {
      _landing = true;
      Motion.play(context, _drop);
    } else if (widget.books.length < oldWidget.books.length) {
      _landing = false;
      _drop.value = 1;
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.books.length;
    final tall = widget.books.fold(0.0, (sum, b) => sum + b.thickness);
    final zoom = math.min(1.0, widget.height * 0.86 / math.max(1, tall));
    return Semantics(
      container: true,
      label: '${widget.semanticLabel}, $n',
      excludeSemantics: true,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: SpringBuilder(
          value: zoom,
          spring: MotionSprings.smooth,
          builder: (context, zoom, _) => Transform.scale(
            scale: zoom,
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: _drop,
              builder: (context, _) => _pile(context, zoom),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pile(BuildContext context, double zoom) {
    final t = _drop.value;
    final n = widget.books.length;
    final fall = (t / _hit).clamp(0.0, 1.0);
    final after = math.max(0.0, t - _hit);
    // Settles like a spring that was hit once.
    final ring = t <= _hit || t == 1
        ? 0.0
        : math.exp(-after * 6.5) * (1 - Curves.easeIn.transform(t));
    final press = ring * math.sin(after * 30).abs() * 0.1;
    final sway = ring * math.sin(after * 24) * 0.05 * widget.wobble;
    var base = 0.0;
    final books = <Widget>[];
    for (final (i, book) in widget.books.indexed) {
      final top = i == n - 1;
      // Nobody piles books in a straight line.
      final aside = math.sin(i * 2.4 + 0.6) * 11;
      final share = n < 2 ? 0.0 : i / (n - 1);
      final lift = top && fall < 1
          ? (widget.height / math.max(0.2, zoom) + 40) * (1 - fall * fall)
          : 0.0;
      books.add(
        Positioned(
          bottom: base * (1 - press) + lift,
          child: Transform.translate(
            offset: Offset(aside + sway * share * share * 190, 0),
            child: Transform.rotate(
              angle:
                  sway * share * (top ? 1.3 : 0.7) +
                  (top ? (1 - fall) * 0.16 : 0),
              child: _book(book),
            ),
          ),
        ),
      );
      base += book.thickness;
    }
    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: books,
    );
  }

  Widget _book(TowerBook book) => CustomPaint(
    painter: _SpinePainter(book.color),
    child: SizedBox(
      width: book.length,
      height: book.thickness,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              book.title,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 15,
                height: 1.1,
                fontWeight: FontWeight.w600,
                color: book.textColor,
              ).merge(widget.titleStyle),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SpinePainter extends CustomPainter {
  _SpinePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(4),
    );
    canvas
      ..drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.white, 0.16)!,
              color,
              Color.lerp(color, Colors.black, 0.26)!,
            ],
            stops: const [0, 0.4, 1],
          ).createShader(Offset.zero & size),
      )
      // Bands of the binding.
      ..drawRect(
        Rect.fromLTWH(11, 0, 3, size.height),
        Paint()..color = const Color(0x40FFFFFF),
      )
      ..drawRect(
        Rect.fromLTWH(size.width - 14, 0, 3, size.height),
        Paint()..color = const Color(0x40FFFFFF),
      );
  }

  @override
  bool shouldRepaint(_SpinePainter old) => old.color != color;
}
