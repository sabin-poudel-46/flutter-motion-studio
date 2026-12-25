import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A button that leans toward a nearby finger or pointer.
///
/// The label moves further than the surface, which gives the pull some depth.
/// Leave [reach] pixels of free space around it.
class MagneticButton extends StatefulWidget {
  /// Creates a magnetic button.
  const MagneticButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.reach = 56,
    this.strength = 0.42,
    this.labelStrength = 0.24,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 34, vertical: 20),
    this.radius = 40,
    this.semanticLabel,
  });

  /// Button content.
  final Widget child;

  /// Called on tap.
  final VoidCallback? onPressed;

  /// Distance beyond the edge at which the pull begins.
  final double reach;

  /// How far the surface follows, as a fraction of the pointer's distance.
  final double strength;

  /// Additional movement of the content.
  final double labelStrength;

  /// Surface colour. Defaults to primary.
  final Color? color;

  /// Padding around the content.
  final EdgeInsets padding;

  /// Corner radius.
  final double radius;

  /// Accessibility label.
  final String? semanticLabel;

  @override
  State<MagneticButton> createState() => _MagneticButtonState();
}

class _MagneticButtonState extends State<MagneticButton> {
  Offset _pull = Offset.zero;
  bool _near = false;
  bool _pressed = false;

  void _track(Offset local) {
    if (!mounted) return;
    final size = context.size;
    if (size == null) return;
    final inside = (Offset.zero & size).contains(local);
    setState(() {
      _near = inside;
      _pull = inside ? local - size.center(Offset.zero) : Offset.zero;
    });
  }

  void _release() {
    if (!mounted) return;
    setState(() {
      _near = false;
      _pressed = false;
      _pull = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spring = _near ? MotionSprings.snappy : MotionSprings.elastic;
    final target = Motion.reduced(context) ? Offset.zero : _pull;
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.semanticLabel,
      onTap: widget.onPressed,
      child: MouseRegion(
        onHover: (e) => _track(e.localPosition),
        onExit: (_) => _release(),
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => _track(e.localPosition),
          onPointerMove: (e) => _track(e.localPosition),
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: Padding(
            padding: EdgeInsets.all(widget.reach),
            child: SpringOffsetBuilder(
              value: target,
              spring: spring,
              child: widget.child,
              builder: (context, pull, child) => Transform.translate(
                offset: pull * widget.strength,
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _pressed = true),
                  onTapCancel: () => setState(() => _pressed = false),
                  onTap: widget.onPressed,
                  child: SpringBuilder(
                    value: _pressed ? 0.94 : 1,
                    spring: MotionSprings.bouncy,
                    builder: (context, scale, content) =>
                        Transform.scale(scale: scale, child: content),
                    child: Container(
                      padding: widget.padding,
                      decoration: BoxDecoration(
                        color: widget.color ?? scheme.primary,
                        borderRadius: BorderRadius.circular(widget.radius),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0x33000000),
                            blurRadius: 14 + pull.distance * 0.2,
                            offset: Offset(0, 6) - pull * 0.08,
                          ),
                        ],
                      ),
                      child: Transform.translate(
                        offset: pull * widget.labelStrength,
                        child: child,
                      ),
                    ),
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
