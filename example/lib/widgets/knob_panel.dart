import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/entry.dart';

/// Controls for every tunable property of an entry.
class KnobPanel extends StatelessWidget {
  const KnobPanel({
    super.key,
    required this.knobs,
    required this.overrides,
    required this.onChanged,
  });

  final List<Knob> knobs;
  final Map<String, Object> overrides;
  final void Function(String id, Object value) onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final knob in knobs)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _build(context, knob),
        ),
    ],
  );

  Widget _build(BuildContext context, Knob knob) {
    final value = overrides[knob.id] ?? knob.initial;
    void set(Object v) => onChanged(knob.id, v);
    return switch (knob) {
      final RangeKnob k => _Range(
        knob: k,
        value: value as double,
        onChanged: set,
      ),
      final ColorKnob k => _Colors(
        knob: k,
        value: value as Color,
        onChanged: set,
      ),
      final ChoiceKnob<Enum> k => _Choices(
        knob: k,
        value: value as Enum,
        onChanged: set,
      ),
      final SwitchKnob k => Row(
        children: [
          Expanded(child: _Label(k.label)),
          StretchToggle(
            value: value as bool,
            onChanged: set,
            semanticLabel: k.label,
            activeColor: Theme.of(context).colorScheme.primary,
            thumbColor: Theme.of(context).colorScheme.onPrimary,
          ),
        ],
      ),
    };
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleMedium);
}

class _Range extends StatelessWidget {
  const _Range({
    required this.knob,
    required this.value,
    required this.onChanged,
  });
  final RangeKnob knob;
  final double value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Whole steps where the unit is whole, hundredths of the range elsewhere.
    final divisions = switch (knob.unit) {
      ' ms' => ((knob.max - knob.min) / 10).round(),
      _ when knob.decimals == 0 => (knob.max - knob.min).round(),
      _ => 100,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _Label(knob.label)),
            Text(
              knob.format(value),
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            activeTrackColor: scheme.onSurface,
            inactiveTrackColor: scheme.outlineVariant,
            thumbColor: scheme.onSurface,
            overlayColor: scheme.onSurface.withValues(alpha: 0.08),
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 9,
              elevation: 0,
            ),
            trackShape: const _FullWidthTrack(),
          ),
          child: Semantics(
            label: knob.label,
            child: Slider(
              value: value.clamp(knob.min, knob.max),
              min: knob.min,
              max: knob.max,
              divisions: divisions,
              semanticFormatterCallback: knob.format,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _FullWidthTrack extends RoundedRectSliderTrackShape {
  const _FullWidthTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight!;
    return Rect.fromLTWH(
      offset.dx,
      offset.dy + (parentBox.size.height - height) / 2,
      parentBox.size.width,
      height,
    );
  }
}

class _Colors extends StatelessWidget {
  const _Colors({
    required this.knob,
    required this.value,
    required this.onChanged,
  });
  final ColorKnob knob;
  final Color value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Label(knob.label),
      const SizedBox(height: 6),
      Wrap(
        children: [
          for (final (i, color) in knob.options.indexed)
            Semantics(
              button: true,
              selected: color == value,
              label: '${knob.label} ${i + 1}',
              child: InkResponse(
                radius: 24,
                onTap: () => onChanged(color),
                child: SizedBox.square(
                  dimension: 46,
                  child: Center(
                    child: SpringBuilder(
                      value: color == value ? 1 : 0,
                      spring: MotionSprings.bouncy,
                      builder: (context, t, _) => Stack(
                        alignment: Alignment.center,
                        children: [
                          _Disc(
                            size: 34 + 6 * t,
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: t.clamp(0, 1)),
                          ),
                          _Disc(
                            size: 34 + t,
                            color: Theme.of(context).scaffoldBackgroundColor,
                          ),
                          _Disc(size: 34 - 4 * t, color: color),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

class _Disc extends StatelessWidget {
  const _Disc({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.knob,
    required this.value,
    required this.onChanged,
  });
  final ChoiceKnob<Enum> knob;
  final Enum value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(knob.label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final option in knob.options)
              ChoiceChip(
                label: Text(option.name),
                selected: option == value,
                showCheckmark: false,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                selectedColor: scheme.primary,
                backgroundColor: scheme.surfaceContainerHighest,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: option == value ? scheme.onPrimary : scheme.onSurface,
                ),
                onSelected: (_) => onChanged(option),
              ),
          ],
        ),
      ],
    );
  }
}
