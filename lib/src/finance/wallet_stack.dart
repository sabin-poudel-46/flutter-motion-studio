import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A pile of cards. Tap one to draw it out; the rest slip to the bottom.
class WalletStack extends StatelessWidget {
  /// Creates a wallet.
  const WalletStack({
    super.key,
    required this.cards,
    required this.selected,
    required this.onSelected,
    this.labels = const [],
    this.height = 330,
    this.peek = 54,
    this.tuckedPeek = 12,
    this.aspectRatio = 1.6,
    this.radius = 20,
    this.spring,
  });

  /// Card faces, back to front.
  final List<Widget> cards;

  /// Index of the drawn card, or null when all are in the pile.
  final int? selected;

  /// Called with the tapped card, or null when the drawn card is put back.
  final ValueChanged<int?> onSelected;

  /// Names of the cards for accessibility.
  final List<String> labels;

  /// Total height.
  final double height;

  /// How much of each card shows in the pile.
  final double peek;

  /// How much of each card shows once tucked away.
  final double tuckedPeek;

  /// Card width divided by height.
  final double aspectRatio;

  /// Corner radius.
  final double radius;

  /// Spring of every move. Defaults to a quick one with little overshoot.
  final SpringDescription? spring;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: LayoutBuilder(
      builder: (context, box) {
        final cardHeight = box.maxWidth / aspectRatio;
        final n = cards.length;
        // The pile compresses if it would not fit.
        final step = n < 2
            ? 0.0
            : peek.clamp(0.0, ((height - cardHeight) / (n - 1)).abs());
        final drawn = selected;
        var tucked = 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < n; i++)
              _card(
                context,
                i,
                cardHeight,
                y: drawn == null
                    ? step * i
                    : drawn == i
                    ? 0
                    : height - 46 + tuckedPeek * (tucked++) - tuckedPeek,
                scale: drawn == null || drawn == i
                    ? 1
                    : 0.92 + 0.02 * tucked.clamp(0, 4),
              ),
          ],
        );
      },
    ),
  );

  Widget _card(
    BuildContext context,
    int i,
    double cardHeight, {
    required double y,
    required double scale,
  }) {
    final isDrawn = selected == i;
    // Cards leave one after another rather than as a slab.
    final feel =
        spring ??
        SpringDescription.withDurationAndBounce(
          duration: Duration(milliseconds: 420 + 45 * i),
          bounce: 0.16,
        );
    return Positioned(
      key: ValueKey(i),
      left: 0,
      right: 0,
      top: 0,
      height: cardHeight,
      child: SpringBuilder(
        value: y,
        spring: feel,
        child: Semantics(
          button: true,
          selected: isDrawn,
          label: i < labels.length ? labels[i] : 'Card ${i + 1}',
          child: GestureDetector(
            onTap: () => onSelected(isDrawn ? null : i),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x2E000000),
                    blurRadius: 18,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: ExcludeSemantics(child: cards[i]),
              ),
            ),
          ),
        ),
        builder: (context, y, child) => Transform.translate(
          offset: Offset(0, y),
          child: SpringBuilder(
            value: scale,
            spring: feel,
            child: child,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
