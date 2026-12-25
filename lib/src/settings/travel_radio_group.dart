import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// An option in a [TravelRadioGroup].
class TravelRadioOption<T> {
  /// Creates an option.
  const TravelRadioOption({
    required this.value,
    required this.label,
    this.hint,
  });

  /// Value reported when chosen.
  final T value;

  /// Primary text.
  final String label;

  /// Secondary text.
  final String? hint;
}

/// Radio list in which a single dot travels from option to option.
///
/// The dot stretches into a droplet on the way, so the eye is carried from the
/// old choice to the new one.
class TravelRadioGroup<T> extends StatefulWidget {
  /// Creates a radio group.
  const TravelRadioGroup({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.rowHeight = 60,
    this.radioSize = 26,
    this.color,
  });

  /// Options, top to bottom.
  final List<TravelRadioOption<T>> options;

  /// Selected value.
  final T value;

  /// Called with the chosen value.
  final ValueChanged<T> onChanged;

  /// Height of each row at the default text scale.
  final double rowHeight;

  /// Outer diameter of each ring.
  final double radioSize;

  /// Dot and ring colour. Defaults to primary.
  final Color? color;

  @override
  State<TravelRadioGroup<T>> createState() => _TravelRadioGroupState<T>();
}

class _TravelRadioGroupState<T> extends State<TravelRadioGroup<T>> {
  bool _down = true;

  static final _lead = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 280),
    bounce: 0.1,
  );
  static final _trail = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 500),
    bounce: 0.24,
  );

  int _indexOf(T value) => widget.options.indexWhere((o) => o.value == value);

  @override
  void didUpdateWidget(TravelRadioGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _down = _indexOf(widget.value) > _indexOf(oldWidget.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    final time = Motion.duration(context, const Duration(milliseconds: 260));
    final row = MediaQuery.textScalerOf(context).scale(widget.rowHeight);
    final dot = widget.radioSize * 0.46;
    final selected = _indexOf(widget.value);
    final top = row * selected + (row - dot) / 2;

    return Stack(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, option) in widget.options.indexed)
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: i == selected,
                label: option.label,
                hint: option.hint,
                excludeSemantics: true,
                onTap: () => widget.onChanged(option.value),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onChanged(option.value),
                  child: SizedBox(
                    height: row,
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: time,
                          width: widget.radioSize,
                          height: widget.radioSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              width: 2,
                              color: i == selected ? color : scheme.outline,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedDefaultTextStyle(
                                duration: time,
                                style: DefaultTextStyle.of(context).style
                                    .copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: i == selected
                                          ? scheme.onSurface
                                          : scheme.onSurfaceVariant,
                                    ),
                                child: Text(
                                  option.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (option.hint != null)
                                Text(
                                  option.hint!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (selected >= 0)
          SpringBuilder(
            value: top,
            spring: _down ? _trail : _lead,
            builder: (context, head, _) => SpringBuilder(
              value: top + dot,
              spring: _down ? _lead : _trail,
              builder: (context, tail, _) {
                final length = (tail - head).clamp(dot * 0.7, double.infinity);
                // Volume is conserved: longer means thinner.
                final width = dot * (dot / length).clamp(0.45, 1.15);
                return Positioned(
                  left: (widget.radioSize - width) / 2,
                  top: head,
                  child: IgnorePointer(
                    child: Container(
                      width: width,
                      height: length,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(dot),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
