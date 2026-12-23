import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A button for destructive actions that must be held, not tapped.
///
/// Letting go early drains the fill back out, which explains the interaction
/// without a word of instruction.
class HoldToConfirm extends StatefulWidget {
  /// Creates a hold-to-confirm button.
  const HoldToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.confirmedLabel = 'Done',
    this.icon = Icons.delete_outline_rounded,
    this.holdDuration = const Duration(milliseconds: 1400),
    this.color,
    this.height = 58,
    this.width = 260,
    this.resetAfter = const Duration(milliseconds: 1600),
  });

  /// Label, such as "Hold to delete".
  final String label;

  /// Called once when the fill completes.
  final VoidCallback onConfirmed;

  /// Label after confirming.
  final String confirmedLabel;

  /// Leading icon.
  final IconData icon;

  /// How long to hold.
  final Duration holdDuration;

  /// Fill colour. Defaults to the theme's error colour.
  final Color? color;

  /// Button height.
  final double height;

  /// Button width.
  final double width;

  /// Time before returning to rest. Zero keeps the confirmed state.
  final Duration resetAfter;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: widget.holdDuration,
    reverseDuration: const Duration(milliseconds: 320),
  )..addStatusListener(_onStatus);
  bool _held = false;
  bool _confirmed = false;

  void _onStatus(AnimationStatus status) {
    if (!status.isCompleted || _confirmed) return;
    setState(() {
      _confirmed = true;
      _held = false;
    });
    widget.onConfirmed();
    if (widget.resetAfter > Duration.zero) {
      Future<void>.delayed(widget.resetAfter, () {
        if (!mounted) return;
        setState(() => _confirmed = false);
        _fill.value = 0;
      });
    }
  }

  void _down() {
    if (_confirmed) return;
    setState(() => _held = true);
    // The hold is a safeguard, not decoration, so it stays timed even when
    // motion is reduced.
    _fill.forward();
  }

  void _up() {
    if (!mounted) return;
    if (!_held) return;
    setState(() => _held = false);
    _fill.reverse();
  }

  @override
  void didUpdateWidget(HoldToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fill.duration = widget.holdDuration;
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.error;
    final time = Motion.duration(context, const Duration(milliseconds: 320));
    Widget face(Color ink) => Center(
      child: AnimatedSwitcher(
        duration: time,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: Row(
          key: ValueKey(_confirmed),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _confirmed ? Icons.check_rounded : widget.icon,
              size: 21,
              color: ink,
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                _confirmed ? widget.confirmedLabel : widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      label: _confirmed ? widget.confirmedLabel : widget.label,
      excludeSemantics: true,
      // Assistive technology cannot hold; its activation is already deliberate.
      onLongPress: _confirmed ? null : () => _fill.value = 1,
      child: Listener(
        onPointerDown: (_) => _down(),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: SpringBuilder(
          value: _held ? 0.96 : 1,
          spring: _confirmed ? MotionSprings.elastic : MotionSprings.snappy,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.height / 2),
              child: ColoredBox(
                color: color.withValues(alpha: 0.13),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    face(color),
                    // A second copy, clipped to the fill, inverts the label
                    // exactly at the moving edge.
                    AnimatedBuilder(
                      animation: _fill,
                      builder: (context, child) => ClipPath(
                        clipper: _EdgeClipper(_fill.value),
                        child: child,
                      ),
                      child: ColoredBox(
                        color: color,
                        child: face(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EdgeClipper extends CustomClipper<Path> {
  _EdgeClipper(this.t);

  final double t;

  @override
  Path getClip(Size size) {
    final bulge = size.height * 0.35;
    final x = (size.width + bulge) * t - bulge;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(x, 0)
      ..quadraticBezierTo(x + bulge * 2, size.height / 2, x, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_EdgeClipper old) => old.t != t;
}
