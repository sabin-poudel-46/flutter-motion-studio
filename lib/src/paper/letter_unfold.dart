import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A letter folded in three that opens one fold after the other.
class LetterUnfold extends StatelessWidget {
  /// Creates a folded letter.
  const LetterUnfold({
    super.key,
    required this.open,
    required this.child,
    this.onTap,
    this.size = const Size(230, 300),
    this.paperColor = const Color(0xFFFBF5E6),
    this.perspective = 0.0012,
    this.duration = const Duration(milliseconds: 1300),
    this.onOpened,
    this.semanticLabel = 'Letter',
  });

  /// Whether the letter is open.
  final bool open;

  /// The whole page, laid out at [size].
  final Widget child;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Size of the open letter.
  final Size size;

  /// Paper colour, also used for the back.
  final Color paperColor;

  /// Strength of the perspective.
  final double perspective;

  /// Time to open. Folding is a little quicker.
  final Duration duration;

  /// Called when the letter lies open.
  final VoidCallback? onOpened;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final page = SizedBox.fromSize(
      size: size,
      child: ColoredBox(color: paperColor, child: child),
    );
    return Semantics(
      button: onTap != null,
      expanded: open,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.fromSize(
          size: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: open ? 1 : 0),
            duration: Motion.duration(
              context,
              open ? duration : duration * 0.8,
            ),
            onEnd: () {
              if (open) Motion.report(onOpened);
            },
            builder: (context, t, _) {
              if (t == 1) return page;
              final top = Curves.easeInOutCubic.transform(
                (t / 0.62).clamp(0, 1),
              );
              final bottom = Curves.easeInOutCubic.transform(
                ((t - 0.38) / 0.62).clamp(0, 1),
              );
              return ExcludeSemantics(
                excluding: !open,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _panel(1, 0, page),
                    _panel(2, math.pi * (1 - bottom), page),
                    _panel(0, math.pi * (1 - top), page),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _panel(int index, double angle, Widget page) {
    final h = size.height / 3;
    final back = angle > math.pi / 2;
    final slice = ClipRect(
      child: OverflowBox(
        alignment: Alignment(0, index - 1),
        minHeight: size.height,
        maxHeight: size.height,
        child: page,
      ),
    );
    // Turned away from the light it darkens; its back is a shade deeper.
    final shade = 0.26 * math.sin(angle) + (back ? 0.05 : 0);
    return Positioned(
      left: 0,
      top: h * index,
      width: size.width,
      height: h,
      child: Transform(
        alignment: index == 0 ? Alignment.bottomCenter : Alignment.topCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, perspective)
          ..rotateX(index == 0 ? angle : -angle),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: paperColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: back ? 0.16 : 0.08),
                blurRadius: 8,
              ),
            ],
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: shade.clamp(0, 1)),
            ),
            child: back ? const SizedBox.expand() : slice,
          ),
        ),
      ),
    );
  }
}
