import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// An action in a [RadialMenu].
class RadialAction {
  /// Creates an action.
  const RadialAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  /// Icon.
  final IconData icon;

  /// Accessibility label and tooltip.
  final String label;

  /// Called when chosen. The menu closes itself.
  final VoidCallback onPressed;

  /// Button colour. Defaults to the secondary container colour.
  final Color? color;
}

/// A floating button that deals its actions out along an arc.
class RadialMenu extends StatefulWidget {
  /// Creates a radial menu.
  const RadialMenu({
    super.key,
    required this.actions,
    this.radius = 118,
    this.startAngle = -math.pi,
    this.sweep = math.pi / 2,
    this.buttonSize = 60,
    this.actionSize = 50,
    this.color,
    this.duration = const Duration(milliseconds: 560),
    this.alignment = Alignment.bottomRight,
    this.openLabel = 'Open menu',
    this.closeLabel = 'Close menu',
  });

  /// Actions in the order they are dealt.
  final List<RadialAction> actions;

  /// Distance of the actions from the button.
  final double radius;

  /// Angle of the first action. Zero points right, positive is clockwise.
  final double startAngle;

  /// Angle between the first and last action.
  final double sweep;

  /// Main button diameter.
  final double buttonSize;

  /// Action button diameter.
  final double actionSize;

  /// Main button colour. Defaults to primary.
  final Color? color;

  /// Time to open fully.
  final Duration duration;

  /// Corner of the available space that holds the button.
  final Alignment alignment;

  /// Accessibility label while closed.
  final String openLabel;

  /// Accessibility label while open.
  final String closeLabel;

  @override
  State<RadialMenu> createState() => _RadialMenuState();
}

class _RadialMenuState extends State<RadialMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.duration * 0.55,
  );
  bool _open = false;

  void _toggle() {
    setState(() => _open = !_open);
    if (Motion.reduced(context)) {
      _controller.value = _open ? 1 : 0;
    } else {
      _open ? _controller.forward() : _controller.reverse();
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
    // Large enough to hit-test actions at full extent in any direction.
    final extent = widget.radius + widget.actionSize;
    final count = widget.actions.length;
    return Align(
      alignment: widget.alignment,
      child: SizedBox(
        width: math.max(extent, widget.buttonSize),
        height: math.max(extent, widget.buttonSize),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Stack(
            clipBehavior: Clip.none,
            alignment: widget.alignment,
            children: [
              for (final (i, action) in widget.actions.indexed)
                _buildAction(context, scheme, action, i, count),
              SizedBox.square(
                dimension: widget.buttonSize,
                child: FloatingActionButton(
                  heroTag: null,
                  elevation: 3,
                  shape: const CircleBorder(),
                  tooltip: _open ? widget.closeLabel : widget.openLabel,
                  backgroundColor: widget.color ?? scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  onPressed: _toggle,
                  child: Transform.rotate(
                    angle:
                        math.pi *
                        0.75 *
                        const SpringCurve(
                          damping: 0.62,
                        ).transform(_controller.value),
                    child: const Icon(Icons.add_rounded, size: 30),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAction(
    BuildContext context,
    ColorScheme scheme,
    RadialAction action,
    int i,
    int count,
  ) {
    final start = count == 1 ? 0.0 : i / (count - 1) * 0.35;
    final t = Interval(start, start + 0.65).transform(_controller.value);
    final closing = _controller.status == AnimationStatus.reverse;
    final out = closing
        ? Curves.easeInOut.transform(t)
        : const SpringCurve(damping: 0.58).transform(t);
    final angle =
        widget.startAngle +
        (count == 1 ? widget.sweep / 2 : widget.sweep * i / (count - 1));
    final inset = (widget.buttonSize - widget.actionSize) / 2;
    final nudge = Offset(
      -widget.alignment.x * inset,
      -widget.alignment.y * inset,
    );
    return Transform.translate(
      offset: nudge + Offset.fromDirection(angle, widget.radius * out),
      child: Transform.rotate(
        angle: -math.pi * 0.6 * (1 - out),
        child: Transform.scale(
          scale: 0.3 + 0.7 * out,
          child: Opacity(
            opacity: (t * 3).clamp(0, 1),
            child: IgnorePointer(
              ignoring: !_open,
              child: ExcludeSemantics(
                excluding: !_open,
                child: SizedBox.square(
                  dimension: widget.actionSize,
                  child: IconButton.filled(
                    tooltip: action.label,
                    style: IconButton.styleFrom(
                      backgroundColor:
                          action.color ?? scheme.secondaryContainer,
                      foregroundColor: action.color == null
                          ? scheme.onSecondaryContainer
                          : Colors.white,
                    ),
                    onPressed: () {
                      _toggle();
                      action.onPressed();
                    },
                    icon: Icon(action.icon, size: 22),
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
