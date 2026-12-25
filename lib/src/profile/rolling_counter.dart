import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A number whose digits roll into place like an odometer.
class RollingCounter extends StatelessWidget {
  /// Creates a rolling number.
  const RollingCounter({
    super.key,
    required this.value,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.separator = ',',
    this.duration = const Duration(milliseconds: 900),
    this.digitDelay = 0.14,
    this.curve = MotionCurves.enter,
    this.rollOnFirstBuild = true,
  }) : assert(value >= 0, 'RollingCounter shows non-negative numbers');

  /// Number to show.
  final int value;

  /// Text style. Tabular figures are applied automatically.
  final TextStyle? style;

  /// Text before the number, such as a currency symbol.
  final String prefix;

  /// Text after the number.
  final String suffix;

  /// Thousands separator. Pass an empty string for none.
  final String separator;

  /// Time for the leading digit to settle.
  final Duration duration;

  /// Extra time per following digit, as a fraction of [duration].
  final double digitDelay;

  /// Easing of each digit.
  final Curve curve;

  /// Whether digits roll up from zero when first shown.
  final bool rollOnFirstBuild;

  @override
  Widget build(BuildContext context) {
    final digits = value.toString();
    final text = DefaultTextStyle.of(context).style
        .merge(style)
        .copyWith(
          height: 1.2,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    final time = Motion.duration(context, duration);
    final painter = TextPainter(
      text: TextSpan(text: '0', style: text),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final cell = painter.size;
    painter.dispose();

    return Semantics(
      label: '$prefix$value$suffix',
      excludeSemantics: true,
      child: MotionSize(
        duration: time * 0.5,
        curve: curve,
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        // Long numbers shrink instead of overflowing.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              if (prefix.isNotEmpty) Text(prefix, style: text),
              for (var i = 0; i < digits.length; i++) ...[
                if (i > 0 &&
                    (digits.length - i) % 3 == 0 &&
                    separator.isNotEmpty)
                  Text(
                    separator,
                    key: ValueKey('s${digits.length - i}'),
                    // Tabular figures would widen the separator as well.
                    style: text.copyWith(fontFeatures: const []),
                  ),
                _Digit(
                  // Keyed by place value so units stay units as digits are added.
                  key: ValueKey(digits.length - i),
                  digit: int.parse(digits[i]),
                  size: cell,
                  style: text,
                  duration: time * (1 + i * digitDelay),
                  curve: curve,
                  from: rollOnFirstBuild ? 0 : null,
                ),
              ],
              if (suffix.isNotEmpty) Text(suffix, style: text),
            ],
          ),
        ),
      ),
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({
    super.key,
    required this.digit,
    required this.size,
    required this.style,
    required this.duration,
    required this.curve,
    required this.from,
  });

  final int digit;
  final Size size;
  final TextStyle style;
  final Duration duration;
  final Curve curve;
  final double? from;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size.width,
    height: size.height,
    child: ShaderMask(
      // Soft top and bottom edges hide the clip as digits pass through.
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x00000000),
          Color(0xFF000000),
          Color(0xFF000000),
          Color(0x00000000),
        ],
        stops: [0, 0.16, 0.84, 1],
      ).createShader(rect),
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: from, end: digit.toDouble()),
          duration: duration,
          curve: curve,
          builder: (context, position, _) {
            final low = position.floor();
            final fraction = position - low;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (n, shift) in [
                  (low, -fraction),
                  (low + 1, 1 - fraction),
                ])
                  Positioned(
                    left: 0,
                    top: size.height * shift,
                    width: size.width,
                    height: size.height,
                    child: Text(
                      '${n % 10}',
                      style: style,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
