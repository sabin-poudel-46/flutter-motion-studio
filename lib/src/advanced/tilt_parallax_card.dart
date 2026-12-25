import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A layer of a [TiltParallaxCard].
class ParallaxLayer {
  /// Creates a layer. Depth 0 is painted on the card; 1 floats well above it.
  const ParallaxLayer({required this.child, this.depth = 0});

  /// The artwork. It fills the card.
  final Widget child;

  /// Height above the card surface.
  final double depth;
}

/// A card that leans toward the finger, separating its layers in depth.
class TiltParallaxCard extends StatefulWidget {
  /// Creates a tilting card.
  const TiltParallaxCard({
    super.key,
    required this.layers,
    this.maxTilt = 0.32,
    this.travel = 26,
    this.radius = 28,
    this.glare = 0.35,
    this.shadowColor = const Color(0x59000000),
    this.onTap,
  });

  /// Layers, back to front.
  final List<ParallaxLayer> layers;

  /// Largest tilt in radians.
  final double maxTilt;

  /// Shift of a layer at depth 1, in logical pixels.
  final double travel;

  /// Corner radius.
  final double radius;

  /// Peak opacity of the moving highlight.
  final double glare;

  /// Shadow colour.
  final Color shadowColor;

  /// Called on tap.
  final VoidCallback? onTap;

  @override
  State<TiltParallaxCard> createState() => _TiltParallaxCardState();
}

class _TiltParallaxCardState extends State<TiltParallaxCard> {
  Offset _lean = Offset.zero;
  bool _active = false;

  void _track(Offset local) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    setState(() {
      _active = true;
      _lean = Offset(
        (local.dx / size.width * 2 - 1).clamp(-1, 1),
        (local.dy / size.height * 2 - 1).clamp(-1, 1),
      );
    });
  }

  void _rest() => setState(() {
    _active = false;
    _lean = Offset.zero;
  });

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return MouseRegion(
      onHover: (e) => _track(e.localPosition),
      onExit: (_) => _rest(),
      child: GestureDetector(
        onTap: widget.onTap,
        onPanDown: (d) => _track(d.localPosition),
        onPanUpdate: (d) => _track(d.localPosition),
        onPanEnd: (_) => _rest(),
        onPanCancel: _rest,
        child: SpringOffsetBuilder(
          value: reduced ? Offset.zero : _lean,
          spring: _active ? MotionSprings.snappy : MotionSprings.elastic,
          builder: (context, lean, _) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0013)
              ..rotateX(-lean.dy * widget.maxTilt)
              ..rotateY(lean.dx * widget.maxTilt),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                boxShadow: [
                  BoxShadow(
                    color: widget.shadowColor,
                    blurRadius: 34,
                    spreadRadius: -8,
                    offset: Offset(-lean.dx * 18, 20 - lean.dy * 14),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  for (final layer in widget.layers)
                    Transform.translate(
                      offset: lean * widget.travel * layer.depth,
                      child: layer.depth == 0
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(
                                widget.radius,
                              ),
                              child: layer.child,
                            )
                          : layer.child,
                    ),
                  if (widget.glare > 0)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(widget.radius),
                          gradient: RadialGradient(
                            center: Alignment(-lean.dx * 1.1, -lean.dy * 1.1),
                            radius: 1.1,
                            colors: [
                              Color.fromRGBO(
                                255,
                                255,
                                255,
                                widget.glare * lean.distance.clamp(0, 1),
                              ),
                              const Color(0x00FFFFFF),
                            ],
                          ),
                        ),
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
}
