import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One slice of a [DonutChart].
class DonutSlice {
  /// Creates a slice.
  const DonutSlice(this.label, this.value, this.color);

  /// Name of the category.
  final String label;

  /// Amount.
  final double value;

  /// Colour. Belongs to the category, whatever its size or order.
  final Color color;
}

/// Shares of a whole. Tap a slice to pull it out and read it in the middle.
class DonutChart extends StatelessWidget {
  /// Creates a donut chart.
  const DonutChart({
    super.key,
    required this.slices,
    required this.selected,
    required this.onSelected,
    required this.center,
    this.size = 220,
    this.thickness = 34,
    this.lift = 8,
    this.gap = 2.5,
    this.duration = const Duration(milliseconds: 900),
    this.semanticLabel = 'Breakdown',
  });

  /// Slices, clockwise from the top.
  final List<DonutSlice> slices;

  /// Selected slice, or null.
  final int? selected;

  /// Called with the tapped slice, or null when it is tapped again.
  final ValueChanged<int?> onSelected;

  /// Builds the middle for the selected slice, or for the total when null.
  final Widget Function(BuildContext context, DonutSlice? slice) center;

  /// Diameter, lift included.
  final double size;

  /// Ring thickness.
  final double thickness;

  /// How far the selected slice grows outward.
  final double lift;

  /// Space between slices.
  final double gap;

  /// Length of the entrance and of a change of data.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold(0.0, (s, e) => s + e.value);
    String share(DonutSlice s) =>
        '${s.label} ${total <= 0 ? 0 : (s.value / total * 100).round()}%';
    final chosen = selected == null ? null : slices[selected!];
    return Semantics(
      label: semanticLabel,
      value: chosen == null ? slices.map(share).join(', ') : share(chosen),
      onIncrease: () => onSelected(((selected ?? -1) + 1) % slices.length),
      onDecrease: () =>
          onSelected(((selected ?? 0) - 1 + slices.length) % slices.length),
      increasedValue: 'Next slice',
      decreasedValue: 'Previous slice',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final p = d.localPosition - Offset(size / 2, size / 2);
            // Generous toward the middle and the outside.
            if (p.distance < size / 2 - lift - thickness - 14) {
              return onSelected(null);
            }
            var a = (p.direction + math.pi / 2) % (math.pi * 2);
            for (final (i, s) in slices.indexed) {
              a -= s.value / math.max(1e-9, total) * math.pi * 2;
              if (a <= 0) return onSelected(selected == i ? null : i);
            }
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: ValuesBuilder(
                  fromZero: true,
                  duration: duration,
                  // Without data the last value stands in for the open part.
                  values: [
                    for (final s in slices) total <= 0 ? 0 : s.value / total,
                  ],
                  builder: (context, shares) => ValuesBuilder(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    values: [
                      for (var i = 0; i < slices.length; i++)
                        i == selected ? 1 : 0,
                    ],
                    builder: (context, lifts) => CustomPaint(
                      painter: _DonutPainter(
                        shares: shares,
                        lifts: lifts,
                        colors: [for (final s in slices) s.color],
                        thickness: thickness,
                        lift: lift,
                        gap: gap,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: (size - (thickness + lift) * 2) * 0.82,
                child: AnimatedSwitcher(
                  duration: Motion.duration(
                    context,
                    const Duration(milliseconds: 260),
                  ),
                  switchInCurve: const Interval(0.35, 1),
                  switchOutCurve: const Interval(0.65, 1),
                  child: FittedBox(
                    key: ValueKey(selected),
                    fit: BoxFit.scaleDown,
                    child: center(context, chosen),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.shares,
    required this.lifts,
    required this.colors,
    required this.thickness,
    required this.lift,
    required this.gap,
  });

  final List<double> shares;
  final List<double> lifts;
  final List<Color> colors;
  final double thickness;
  final double lift;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - lift;
    final inner = math.max(0.0, outer - thickness);
    final any = lifts.fold(0.0, math.max);
    var from = -math.pi / 2;
    for (final (i, share) in shares.indexed) {
      final sweep = share * math.pi * 2;
      final start = from;
      from += sweep;
      final r = outer + lift * lifts[i];
      // A gap of equal width at both radii, so slices read as cut, not wedged.
      final cutOut = math.min(sweep / 2, gap / 2 / r);
      final cutIn = math.min(sweep / 2, gap / 2 / math.max(1, inner));
      if (sweep - cutOut * 2 <= 0.0001) continue;
      final slice = Path()
        ..arcTo(
          Rect.fromCircle(center: c, radius: r),
          start + cutOut,
          sweep - cutOut * 2,
          true,
        )
        ..arcTo(
          Rect.fromCircle(center: c, radius: inner),
          start + sweep - cutIn,
          -(sweep - cutIn * 2),
          false,
        )
        ..close();
      final dim = any * (1 - lifts[i]);
      canvas.drawPath(
        slice,
        Paint()..color = colors[i].withValues(alpha: 1 - 0.55 * dim),
      );
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}
