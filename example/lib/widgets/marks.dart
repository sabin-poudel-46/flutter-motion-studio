import 'package:material_ui/material_ui.dart';

import '../catalog/entry.dart';

/// Keyframe diamond: filled for explicit, hollow for implicit.
class TechniqueMark extends StatelessWidget {
  const TechniqueMark(this.technique, {super.key, this.size = 11, this.color});
  final Technique technique;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? Theme.of(context).colorScheme.onSurface;
    final explicit = technique == Technique.explicit;
    return Semantics(
      label: technique.label,
      child: SizedBox.square(
        dimension: size * 1.4,
        child: Center(
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: size * 0.86,
              height: size * 0.86,
              decoration: BoxDecoration(
                color: explicit ? ink : null,
                border: Border.all(color: ink, width: 1.6),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One to three rising ticks.
class ComplexityMark extends StatelessWidget {
  const ComplexityMark(this.complexity, {super.key, this.color});
  final Complexity complexity;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${complexity.label} complexity',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 3,
              height: 5.0 + i * 3.5,
              margin: EdgeInsets.only(right: i < 2 ? 2 : 0),
              decoration: BoxDecoration(
                color: i <= complexity.index
                    ? color ?? scheme.onSurface
                    : scheme.outline.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
        ],
      ),
    );
  }
}

/// Text chip used by every filter.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.mark,
    this.count,
    this.color,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget Function(Color color)? mark;
  final int? count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color ?? scheme.onSurface;
    final on = selected
        ? (fill.computeLuminance() > 0.4
              ? const Color(0xFF14171F)
              : Colors.white)
        : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: selected ? fill : scheme.surface,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mark != null) ...[mark!(on), const SizedBox(width: 7)],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: on,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 7),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 13,
                    color: on.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
