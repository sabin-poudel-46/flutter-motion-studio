import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One row of [InlineEditMorph].
class EditableDetail {
  /// Creates a labelled value backed by [controller].
  const EditableDetail({
    required this.label,
    required this.controller,
    this.icon,
    this.keyboardType,
  });

  /// Field name.
  final String label;

  /// Holds the value in both modes.
  final TextEditingController controller;

  /// Optional leading icon.
  final IconData? icon;

  /// Keyboard to request while editing.
  final TextInputType? keyboardType;
}

/// Profile details that turn into a form in place.
///
/// The same text field renders both states, so not a single glyph moves when
/// editing begins; the container grows around it.
class InlineEditMorph extends StatelessWidget {
  /// Creates a set of editable rows.
  const InlineEditMorph({
    super.key,
    required this.details,
    required this.editing,
    this.duration = const Duration(milliseconds: 420),
    this.stagger = 0.18,
    this.accentColor,
    this.radius = 14,
  });

  /// Rows in display order.
  final List<EditableDetail> details;

  /// Whether the rows accept input.
  final bool editing;

  /// Time for one row to change.
  final Duration duration;

  /// Delay between rows as a fraction of [duration].
  final double stagger;

  /// Label and cursor colour while editing. Defaults to primary.
  final Color? accentColor;

  /// Corner radius while editing.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = accentColor ?? scheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, detail) in details.indexed) ...[
          _buildRow(context, scheme, accent, detail, i * stagger),
          AnimatedOpacity(
            duration: Motion.duration(context, duration),
            opacity: editing || i == details.length - 1 ? 0 : 1,
            child: Container(height: 1, color: scheme.outlineVariant),
          ),
        ],
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    ColorScheme scheme,
    Color accent,
    EditableDetail detail,
    double delay,
  ) {
    final time = Motion.duration(context, duration * (1 + delay));
    final start = delay / (1 + delay);
    // Insets must stay positive, so only the pencil may overshoot.
    final curve = Interval(start, 1, curve: MotionCurves.move);
    final pop = Interval(start, 1, curve: const SpringCurve());
    return AnimatedContainer(
      duration: time,
      curve: curve,
      margin: EdgeInsets.symmetric(vertical: editing ? 5 : 0),
      padding: EdgeInsets.fromLTRB(editing ? 14 : 4, 9, editing ? 14 : 4, 9),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: editing ? 0.06 : 0),
        borderRadius: BorderRadius.circular(editing ? radius : 0),
      ),
      child: Row(
        children: [
          if (detail.icon != null) ...[
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                end: editing ? accent : scheme.onSurfaceVariant,
              ),
              duration: time,
              builder: (context, color, _) =>
                  Icon(detail.icon, size: 20, color: color),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedDefaultTextStyle(
                  duration: time,
                  style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: 12.5,
                    color: editing ? accent : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  child: ExcludeSemantics(child: Text(detail.label)),
                ),
                const SizedBox(height: 2),
                Semantics(
                  label: detail.label,
                  child: IgnorePointer(
                    ignoring: !editing,
                    child: TextField(
                      controller: detail.controller,
                      readOnly: !editing,
                      canRequestFocus: editing,
                      keyboardType: detail.keyboardType,
                      cursorColor: accent,
                      style: TextStyle(
                        fontSize: 16,
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: const InputDecoration.collapsed(hintText: ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
          AnimatedScale(
            duration: time,
            curve: pop,
            scale: editing ? 1 : 0,
            child: Icon(Icons.edit_rounded, size: 16, color: accent),
          ),
        ],
      ),
    );
  }
}
