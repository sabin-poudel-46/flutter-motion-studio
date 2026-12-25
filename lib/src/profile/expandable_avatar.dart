import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// An avatar that grows into a full portrait and can be flicked away.
class ExpandableAvatar extends StatefulWidget {
  /// Creates an expandable avatar.
  const ExpandableAvatar({
    super.key,
    required this.child,
    this.size = 84,
    this.expandedRadius = 28,
    this.expandedAspectRatio = 1,
    this.margin = const EdgeInsets.all(20),
    this.caption,
    this.barrierColor = const Color(0xCC14171F),
    this.duration = const Duration(milliseconds: 460),
    this.semanticLabel = 'Profile photo',
  });

  /// The picture. It is laid out at both sizes, so use a cover-fitted image.
  final Widget child;

  /// Collapsed diameter.
  final double size;

  /// Corner radius of the expanded portrait.
  final double expandedRadius;

  /// Width divided by height of the expanded portrait.
  final double expandedAspectRatio;

  /// Minimum distance from the screen edge when expanded.
  final EdgeInsets margin;

  /// Optional content that rises beneath the portrait.
  final Widget? caption;

  /// Colour behind the expanded portrait.
  final Color barrierColor;

  /// Length of the expansion.
  final Duration duration;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<ExpandableAvatar> createState() => _ExpandableAvatarState();
}

class _ExpandableAvatarState extends State<ExpandableAvatar> {
  bool _open = false;

  Future<void> _expand() async {
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    setState(() => _open = true);
    final route = _PortraitRoute(
      origin: origin,
      config: widget,
      duration: Motion.duration(context, widget.duration),
    );
    await navigator.push(route);
    await route.completed;
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    image: true,
    label: widget.semanticLabel,
    child: GestureDetector(
      onTap: _expand,
      child: SizedBox.square(
        dimension: widget.size,
        // Hidden, not removed, while its twin is on the overlay.
        child: Visibility.maintain(
          visible: !_open,
          child: ClipOval(child: widget.child),
        ),
      ),
    ),
  );
}

class _PortraitRoute extends PopupRoute<void> {
  _PortraitRoute({
    required this.origin,
    required this.config,
    required this.duration,
  });

  final Rect origin;
  final ExpandableAvatar config;
  final Duration duration;

  @override
  Color? get barrierColor => config.barrierColor;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Close photo';
  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Material(
    type: MaterialType.transparency,
    child: _Portrait(
      animation: CurvedAnimation(
        parent: animation,
        curve: const SpringCurve(damping: 0.78),
        reverseCurve: MotionCurves.move.flipped,
      ),
      origin: origin,
      config: config,
    ),
  );
}

class _Portrait extends StatefulWidget {
  const _Portrait({
    required this.animation,
    required this.origin,
    required this.config,
  });

  final Animation<double> animation;
  final Rect origin;
  final ExpandableAvatar config;

  @override
  State<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<_Portrait> {
  Offset _drag = Offset.zero;
  bool _dragging = false;
  bool _popped = false;

  void _release(DragEndDetails details) {
    final fast = details.velocity.pixelsPerSecond.distance > 700;
    if (!_popped && (fast || _drag.distance > 90)) {
      _popped = true;
      Navigator.of(context).pop();
    } else {
      setState(() {
        _dragging = false;
        _drag = Offset.zero;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    return LayoutBuilder(
      builder: (context, box) {
        final area = config.margin.deflateRect(Offset.zero & box.biggest);
        final width = math.min(
          area.width,
          area.height * 0.78 * config.expandedAspectRatio,
        );
        final target = Rect.fromCenter(
          center: area.center.translate(0, config.caption == null ? 0 : -28),
          width: width,
          height: width / config.expandedAspectRatio,
        );
        return SpringOffsetBuilder(
          value: _drag,
          spring: _dragging ? _tight : MotionSprings.snappy,
          builder: (context, drag, _) => AnimatedBuilder(
            animation: widget.animation,
            builder: (context, _) {
              final t = widget.animation.value;
              final moved = drag * t.clamp(0, 1);
              final shrink = 1 - (moved.distance / 900).clamp(0.0, 0.3);
              final rect = Rect.lerp(widget.origin, target, t)!;
              final radius =
                  widget.origin.width / 2 +
                  (config.expandedRadius - widget.origin.width / 2) *
                      t.clamp(0, 1);
              return Stack(
                children: [
                  if (config.caption != null)
                    Positioned(
                      left: target.left,
                      right: box.maxWidth - target.right,
                      top: target.bottom + 18 + 24 * (1 - t),
                      child: Opacity(
                        opacity: (t.clamp(0.0, 1.0) - moved.distance / 120)
                            .clamp(0, 1),
                        child: config.caption,
                      ),
                    ),
                  Positioned.fromRect(
                    rect: rect.shift(moved),
                    child: Transform.scale(
                      scale: shrink,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        onPanStart: (_) => _dragging = true,
                        onPanUpdate: (d) => setState(() => _drag += d.delta),
                        onPanEnd: _release,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: config.child,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  static final _tight = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 90),
  );
}
