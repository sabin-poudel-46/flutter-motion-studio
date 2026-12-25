import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A switch whose thumb stretches while pressed and lands with a wobble.
class StretchToggle extends StatefulWidget {
  /// Creates a toggle.
  const StretchToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 64,
    this.height = 38,
    this.activeColor,
    this.inactiveColor,
    this.thumbColor = Colors.white,
    this.activeIcon = Icons.check_rounded,
    this.inactiveIcon = Icons.close_rounded,
    this.spring,
    this.semanticLabel,
  });

  /// Whether the switch is on.
  final bool value;

  /// Called with the new value. Null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Track width.
  final double width;

  /// Track height.
  final double height;

  /// Track colour when on. Defaults to primary.
  final Color? activeColor;

  /// Track colour when off.
  final Color? inactiveColor;

  /// Thumb colour.
  final Color thumbColor;

  /// Icon inside the thumb when on. Null for none.
  final IconData? activeIcon;

  /// Icon inside the thumb when off. Null for none.
  final IconData? inactiveIcon;

  /// Spring moving the thumb. Defaults to [MotionSprings.bouncy].
  final SpringDescription? spring;

  /// Accessibility label.
  final String? semanticLabel;

  @override
  State<StretchToggle> createState() => _StretchToggleState();
}

class _StretchToggleState extends State<StretchToggle> {
  bool _pressed = false;

  void _set(bool value) {
    if (value != widget.value) widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = widget.activeColor ?? scheme.primary;
    final off = widget.inactiveColor ?? scheme.outline.withValues(alpha: 0.55);
    final enabled = widget.onChanged != null;
    final pad = widget.height * 0.1;
    final thumb = widget.height - pad * 2;
    final time = Motion.duration(context, const Duration(milliseconds: 260));

    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticLabel,
      onTap: enabled ? () => _set(!widget.value) : null,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? () => _set(!widget.value) : null,
        onHorizontalDragStart: enabled
            ? (_) => setState(() => _pressed = true)
            : null,
        onHorizontalDragUpdate: enabled
            ? (d) => _set(d.localPosition.dx > widget.width / 2)
            : null,
        onHorizontalDragEnd: enabled
            ? (_) => setState(() => _pressed = false)
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: SizedBox(
            width: widget.width,
            // Keeps the touch target at 48 without inflating the track.
            height: widget.height < 48 ? 48 : widget.height,
            child: Center(
              child: AnimatedContainer(
                duration: time,
                width: widget.width,
                height: widget.height,
                decoration: BoxDecoration(
                  color: widget.value ? on : off,
                  borderRadius: BorderRadius.circular(widget.height / 2),
                ),
                child: SpringBuilder(
                  value: _pressed ? 1 : 0,
                  spring: MotionSprings.snappy,
                  builder: (context, press, _) => SpringBuilder(
                    value: widget.value ? 1 : 0,
                    spring: widget.spring ?? MotionSprings.bouncy,
                    builder: (context, x, _) {
                      final w = thumb * (1 + 0.28 * press);
                      final room = widget.width - pad * 2 - w;
                      // Overshoot is spent on squash, so the thumb never
                      // leaves its track.
                      final over = x < 0 ? -x : (x > 1 ? x - 1 : 0.0);
                      final width = w * (1 - over * 0.9).clamp(0.7, 1);
                      final left = x.clamp(0.0, 1.0) * room;
                      return Stack(
                        children: [
                          Positioned(
                            left: pad + left + (x > 1 ? w - width : 0),
                            top: pad,
                            width: width,
                            height: thumb,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: widget.thumbColor,
                                borderRadius: BorderRadius.circular(thumb / 2),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 5,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: AnimatedSwitcher(
                                duration: time,
                                transitionBuilder: (child, animation) =>
                                    ScaleTransition(
                                      scale: animation,
                                      child: RotationTransition(
                                        turns: Tween<double>(
                                          begin: 0.3,
                                          end: 0,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    ),
                                child: Icon(
                                  widget.value
                                      ? widget.activeIcon
                                      : widget.inactiveIcon,
                                  key: ValueKey(widget.value),
                                  size: thumb * 0.62,
                                  color: widget.value ? on : off,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
