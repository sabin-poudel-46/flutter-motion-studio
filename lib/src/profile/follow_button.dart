import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Follow button that inverts, resizes and swaps its icon in one move.
class FollowButton extends StatefulWidget {
  /// Creates a follow button.
  const FollowButton({
    super.key,
    required this.following,
    required this.onChanged,
    this.followLabel = 'Follow',
    this.followingLabel = 'Following',
    this.color,
    this.duration = const Duration(milliseconds: 380),
    this.height = 48,
  });

  /// Current state.
  final bool following;

  /// Called with the requested state.
  final ValueChanged<bool>? onChanged;

  /// Label before following.
  final String followLabel;

  /// Label once following.
  final String followingLabel;

  /// Fill colour before following. Defaults to primary.
  final Color? color;

  /// Length of the transition.
  final Duration duration;

  /// Button height.
  final double height;

  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, widget.duration);
    final fill = widget.color ?? scheme.primary;
    final on = widget.following;
    final onFill = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : const Color(0xFF14171F);
    final foreground = on ? scheme.onSurface : onFill;

    return Semantics(
      button: true,
      toggled: on,
      label: on ? widget.followingLabel : widget.followLabel,
      excludeSemantics: true,
      onTap: widget.onChanged == null ? null : () => widget.onChanged!(!on),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onChanged == null ? null : () => widget.onChanged!(!on),
        child: SpringBuilder(
          value: _pressed ? 0.93 : 1,
          spring: MotionSprings.bouncy,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: AnimatedContainer(
            duration: time,
            curve: MotionCurves.enter,
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: on ? fill.withValues(alpha: 0) : fill,
              borderRadius: BorderRadius.circular(widget.height / 2),
              border: Border.all(
                width: 1.5,
                color: on ? scheme.outlineVariant : fill,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: time,
                  switchInCurve: const SpringCurve(damping: 0.55),
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: RotationTransition(
                      turns: Tween<double>(
                        begin: -0.25,
                        end: 0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    on ? Icons.check_rounded : Icons.add_rounded,
                    key: ValueKey(on),
                    size: 20,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 6),
                ClipRect(
                  child: MotionSize(
                    duration: time,
                    curve: MotionCurves.enter,
                    alignment: Alignment.centerLeft,
                    child: AnimatedSwitcher(
                      duration: time,
                      switchInCurve: MotionCurves.enter,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        clipBehavior: Clip.none,
                        children: [
                          // Outgoing text must not hold the old width open.
                          for (final child in previous)
                            Positioned(left: 0, child: child),
                          ?current,
                        ],
                      ),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: Offset(
                              0,
                              child.key == ValueKey(on) ? 0.9 : -0.9,
                            ),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Text(
                        on ? widget.followingLabel : widget.followLabel,
                        key: ValueKey(on),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
