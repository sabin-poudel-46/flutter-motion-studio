import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A dropdown whose menu unfolds from the field like a hinged panel.
class UnfoldDropdown<T> extends StatefulWidget {
  /// Creates a dropdown.
  const UnfoldDropdown({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.iconOf,
    this.hint = 'Select',
    this.height = 54,
    this.radius = 16,
    this.accentColor,
    this.menuColor,
    this.duration = const Duration(milliseconds: 460),
  });

  /// Options.
  final List<T> items;

  /// Selected option.
  final T? value;

  /// Called with the chosen option.
  final ValueChanged<T> onChanged;

  /// Text for an option.
  final String Function(T item) labelOf;

  /// Icon for an option.
  final IconData Function(T item)? iconOf;

  /// Text shown when nothing is selected.
  final String hint;

  /// Height of the field and of each row.
  final double height;

  /// Corner radius.
  final double radius;

  /// Selection and focus colour. Defaults to primary.
  final Color? accentColor;

  /// Menu background.
  final Color? menuColor;

  /// Time to unfold.
  final Duration duration;

  @override
  State<UnfoldDropdown<T>> createState() => _UnfoldDropdownState<T>();
}

class _UnfoldDropdownState<T> extends State<UnfoldDropdown<T>>
    with SingleTickerProviderStateMixin {
  final LayerLink _link = LayerLink();
  final OverlayPortalController _portal = OverlayPortalController();
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: widget.duration,
        reverseDuration: widget.duration * 0.5,
      )..addStatusListener((status) {
        if (status.isDismissed && _portal.isShowing) _portal.hide();
      });
  bool _open = false;

  void _setOpen(bool open) {
    if (_open == open) return;
    setState(() => _open = open);
    if (open) _portal.show();
    if (Motion.reduced(context)) {
      _controller.value = open ? 1 : 0;
    } else {
      open ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;
    final value = widget.value;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _buildMenu,
        child: Semantics(
          button: true,
          expanded: _open,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _setOpen(!_open),
            child: AnimatedContainer(
              duration: Motion.duration(
                context,
                const Duration(milliseconds: 220),
              ),
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: widget.menuColor ?? scheme.surface,
                borderRadius: BorderRadius.circular(widget.radius),
                border: Border.all(
                  width: 1.6,
                  color: _open ? accent : scheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  if (value != null && widget.iconOf != null) ...[
                    Icon(widget.iconOf!(value), size: 20, color: accent),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      value == null ? widget.hint : widget.labelOf(value),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: value == null
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                  RotationTransition(
                    turns: _controller.drive(
                      Tween<double>(
                        begin: 0,
                        end: 0.5,
                      ).chain(CurveTween(curve: MotionCurves.move)),
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final box = this.context.findRenderObject();
    final width = box is RenderBox ? box.size.width : 200.0;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTap: () => _setOpen(false),
          ),
        ),
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomLeft,
          offset: const Offset(0, 8),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) =>
                    _buildPanel(context, _controller.value),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPanel(BuildContext context, double t) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;
    final hinge = const Interval(
      0,
      0.75,
      curve: SpringCurve(damping: 0.72),
    ).transform(t);
    final reveal = const Interval(
      0,
      0.6,
      curve: MotionCurves.enter,
    ).transform(t);
    return Opacity(
      opacity: const Interval(0, 0.25).transform(t),
      child: Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0016)
          ..rotateX(-math.pi / 2.6 * (1 - hinge)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.16 * reveal),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Material(
            color: widget.menuColor ?? scheme.surface,
            borderRadius: BorderRadius.circular(widget.radius),
            clipBehavior: Clip.antiAlias,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 0.35 + 0.65 * reveal,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, item) in widget.items.indexed)
                      _buildItem(scheme, accent, item, i, t),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(ColorScheme scheme, Color accent, T item, int i, double t) {
    final start = 0.15 + 0.4 * i / widget.items.length;
    final p = Interval(
      start,
      math.min(1, start + 0.45),
      curve: MotionCurves.enter,
    ).transform(t);
    final selected = item == widget.value;
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, -12 * (1 - p)),
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.radius - 6),
            onTap: () {
              widget.onChanged(item);
              _setOpen(false);
            },
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: selected ? accent.withValues(alpha: 0.12) : null,
                borderRadius: BorderRadius.circular(widget.radius - 6),
              ),
              child: Row(
                children: [
                  if (widget.iconOf != null) ...[
                    Icon(
                      widget.iconOf!(item),
                      size: 20,
                      color: selected ? accent : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      widget.labelOf(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_rounded, size: 19, color: accent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
