import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A price that shows how it got there.
///
/// When a discount applies, the old price steps aside, shrinks and is struck
/// through while the new one counts down in its place and the saving pops in.
class PriceDrop extends StatelessWidget {
  /// Creates a price.
  const PriceDrop({
    super.key,
    required this.price,
    this.salePrice,
    this.format,
    this.style,
    this.saleColor,
    this.oldColor,
    this.duration = const Duration(milliseconds: 900),
    this.curve = MotionCurves.move,
    this.showSaving = true,
  });

  /// Regular price.
  final double price;

  /// Discounted price, or null when there is no offer.
  final double? salePrice;

  /// Formats an amount. Defaults to a dollar sign and two decimals.
  final String Function(double amount)? format;

  /// Style of the main price.
  final TextStyle? style;

  /// Colour of the discounted price and the saving. Defaults to primary.
  final Color? saleColor;

  /// Colour of the struck price.
  final Color? oldColor;

  /// Length of the whole change.
  final Duration duration;

  /// Easing of the exchange.
  final Curve curve;

  /// Whether to show the percentage saved.
  final bool showSaving;

  static String _dollars(double v) => '\$${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final write = format ?? _dollars;
    final sale = salePrice;
    final onSale = sale != null && sale < price;
    final time = Motion.duration(context, duration);
    final base = DefaultTextStyle.of(context).style
        .merge(
          const TextStyle(
            fontSize: 44,
            height: 1.1,
            letterSpacing: -1.4,
            fontWeight: FontWeight.w800,
          ),
        )
        .merge(style);
    return Semantics(
      label: onSale ? '${write(sale)}, was ${write(price)}' : write(price),
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: onSale ? sale : price),
          duration: time,
          curve: curve,
          builder: (context, amount, _) => TweenAnimationBuilder<double>(
            tween: Tween(end: onSale ? 1 : 0),
            duration: time,
            builder: (context, t, _) => CustomPaint(
              painter: _PricePainter(
                t: t,
                curve: curve,
                now: write(amount),
                old: write(price),
                saving: showSaving && price > 0
                    ? '−${((1 - (sale ?? amount) / price) * 100).round()}%'
                    : '',
                style: base.copyWith(color: base.color ?? scheme.onSurface),
                saleColor: saleColor ?? scheme.primary,
                onSale: scheme.onPrimary,
                oldColor: oldColor ?? scheme.onSurfaceVariant,
                scaler: MediaQuery.textScalerOf(context),
              ),
              child: SizedBox(
                height: MediaQuery.textScalerOf(
                  context,
                ).scale((base.fontSize ?? 44) * 1.2),
                width: double.infinity,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PricePainter extends CustomPainter {
  _PricePainter({
    required this.t,
    required this.curve,
    required this.now,
    required this.old,
    required this.saving,
    required this.style,
    required this.saleColor,
    required this.onSale,
    required this.oldColor,
    required this.scaler,
  });

  final double t;
  final Curve curve;
  final String now;
  final String old;
  final String saving;
  final TextStyle style;
  final Color saleColor;
  final Color onSale;
  final Color oldColor;
  final TextScaler scaler;

  TextPainter _text(String s, TextStyle style) => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    double at(double begin, double end, [Curve? c]) =>
        Interval(begin, end, curve: c ?? curve).transform(t);
    final aside = at(0, 0.5);
    final arrive = at(0.3, 0.72, MotionCurves.enter);

    final price = _text(
      now,
      style.copyWith(color: Color.lerp(style.color, saleColor, aside)),
    );
    final was = _text(
      old,
      style.copyWith(color: Color.lerp(style.color, oldColor, aside)),
    );
    const small = 0.42;
    final chip = _text(
      saving,
      style.copyWith(
        color: onSale,
        fontSize: (style.fontSize ?? 44) * 0.36,
        letterSpacing: 0,
      ),
    );
    final chipBox = Size(chip.width + 18, chip.height + 8);
    final gap = 12 * aside;
    final full =
        price.width +
        12 +
        was.width * small +
        (saving.isEmpty ? 0 : 10 + chipBox.width);
    // The finished arrangement always fits; long prices scale down together.
    final fit = full > size.width ? size.width / full : 1.0;
    canvas
      ..save()
      ..translate(0, size.height / 2)
      ..scale(fit)
      ..translate(0, -price.height / 2);

    final scale = 1 + (small - 1) * aside;
    final oldAt = Offset(
      (price.width + gap) * aside,
      (price.height * 0.86 - was.height * scale * 0.86) * aside,
    );
    if (t > 0) {
      // The new amount rises from behind the baseline it takes over.
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(-4, -4, price.width + 6, price.height + 4))
        ..translate(0, price.height * (1 - arrive));
      price.paint(canvas, Offset.zero);
      canvas.restore();
    }
    canvas
      ..save()
      ..translate(oldAt.dx, oldAt.dy)
      ..scale(scale);
    was.paint(canvas, Offset.zero);
    final strike = at(0.4, 0.7);
    if (strike > 0) {
      final y = was.height * 0.55;
      canvas.drawLine(
        Offset(-3, y),
        Offset(-3 + (was.width + 6) * strike, y),
        Paint()
          ..color = saleColor
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.2 / scale,
      );
    }
    canvas.restore();

    if (saving.isNotEmpty) {
      final pop = at(0.6, 1, const SpringCurve(damping: 0.5));
      if (pop > 0) {
        final center = Offset(
          price.width + 12 + was.width * small + 10 + chipBox.width / 2,
          oldAt.dy + was.height * small * 0.5,
        );
        canvas
          ..save()
          ..translate(center.dx, center.dy)
          ..rotate(-0.12 * (1 - pop))
          ..scale(pop)
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: chipBox.width,
                height: chipBox.height,
              ),
              Radius.circular(chipBox.height / 2),
            ),
            Paint()..color = saleColor,
          );
        chip.paint(canvas, Offset(-chip.width / 2, -chip.height / 2));
        canvas.restore();
      }
    }
    canvas.restore();
    price.dispose();
    was.dispose();
    chip.dispose();
  }

  @override
  bool shouldRepaint(_PricePainter old) => true;
}
