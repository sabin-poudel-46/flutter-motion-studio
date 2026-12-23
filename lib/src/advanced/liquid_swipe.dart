import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/motion.dart';

/// Pages pulled in from the edge as a swelling wave of liquid.
class LiquidSwipe extends StatefulWidget {
  /// Creates a liquid pager.
  const LiquidSwipe({
    super.key,
    required this.pages,
    this.onPageChanged,
    this.loop = true,
    this.handleColor = Colors.white,
    this.edgePeek = 18,
    this.commitDistance = 0.32,
    this.semanticLabel = 'Next page',
  });

  /// Full-size pages. Give each its own background colour.
  final List<Widget> pages;

  /// Called with the new index.
  final ValueChanged<int>? onPageChanged;

  /// Whether to continue from the last page to the first.
  final bool loop;

  /// Colour of the arrow on the wave.
  final Color handleColor;

  /// How far the next page bulges in at rest.
  final double edgePeek;

  /// Fraction of the width that commits to the next page.
  final double commitDistance;

  /// Accessibility label of the edge handle.
  final String semanticLabel;

  @override
  State<LiquidSwipe> createState() => _LiquidSwipeState();
}

class _LiquidSwipeState extends State<LiquidSwipe>
    with TickerProviderStateMixin {
  /// Reveal progress, 0 at rest and 1 when the next page covers everything.
  late final AnimationController _progress = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _peek = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  int _index = 0;
  double _y = 0.62;
  double _width = 1;
  bool _committing = false;

  bool get _hasNext => widget.loop || _index < widget.pages.length - 1;

  Future<void> _settle(bool commit, double velocity) async {
    if (!commit) {
      if (Motion.reduced(context)) {
        _progress.value = 0;
      } else {
        await _progress.animateWith(
          SpringSimulation(
            MotionSprings.bouncy,
            _progress.value,
            0,
            velocity,
            snapToEnd: true,
          ),
        );
      }
      return;
    }
    _committing = true;
    if (!Motion.reduced(context)) {
      try {
        await _progress
            .animateTo(
              1,
              duration: Duration(
                milliseconds: (620 * (1 - _progress.value)).round().clamp(
                  220,
                  620,
                ),
              ),
              curve: Curves.easeInOutCubic,
            )
            .orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _index = (_index + 1) % widget.pages.length;
      _committing = false;
    });
    _progress.value = 0;
    Motion.play(context, _peek);
    widget.onPageChanged?.call(_index);
  }

  void _update(DragUpdateDetails d, Size size) {
    if (_committing || !_hasNext) return;
    _progress.value = (_progress.value - d.primaryDelta! / (_width * 1.05))
        .clamp(0, 0.95);
    setState(() => _y = (d.localPosition.dy / size.height).clamp(0.12, 0.88));
  }

  void _end(DragEndDetails d) {
    if (_committing || !_hasNext) return;
    final v = -d.primaryVelocity! / _width;
    _settle(
      v > 1.4 || (_progress.value > widget.commitDistance && v > -0.6),
      v,
    );
  }

  @override
  void dispose() {
    _progress.dispose();
    _peek.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.pages.length > 1);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        _width = size.width;
        final next = widget.pages[(_index + 1) % widget.pages.length];
        return GestureDetector(
          onHorizontalDragStart: (_) {
            if (!_committing) _progress.stop();
          },
          onHorizontalDragUpdate: (d) => _update(d, size),
          onHorizontalDragEnd: _end,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: widget.pages[_index]),
              if (_hasNext)
                AnimatedBuilder(
                  animation: Listenable.merge([_progress, _peek]),
                  child: ExcludeSemantics(child: RepaintBoundary(child: next)),
                  builder: (context, child) {
                    final wave = _Wave(
                      size: size,
                      t: _progress.value.clamp(0, 1),
                      y: _y * size.height,
                      peek:
                          widget.edgePeek *
                          MotionCurves.spring.transform(_peek.value),
                    );
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipPath(clipper: _WaveClipper(wave), child: child),
                        Positioned(
                          left: wave.crest + 2,
                          top: wave.y - 24,
                          width: 48,
                          height: 48,
                          child: Opacity(
                            opacity: (1 - wave.t * 2.4).clamp(0, 1),
                            child: Semantics(
                              button: true,
                              label: widget.semanticLabel,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _committing
                                    ? null
                                    : () => _settle(true, 0),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  color: widget.handleColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Geometry of the wave at one instant.
class _Wave {
  _Wave({
    required this.size,
    required this.t,
    required this.y,
    required this.peek,
  });

  final Size size;
  final double t;
  final double y;
  final double peek;

  /// X of the flat part of the edge. The bulge leads; this only follows in the
  /// second half of the swipe.
  double get edge {
    final follow = const Interval(
      0.32,
      1,
      curve: Curves.easeInOut,
    ).transform(t);
    return (size.width - peek) * (1 - follow);
  }

  /// How far the bulge stands out from the flat edge.
  double get bulge {
    final grow = Curves.easeOut.transform((t / 0.45).clamp(0, 1));
    final flatten = const Interval(
      0.45,
      1,
      curve: Curves.easeInOut,
    ).transform(t);
    return (30 + size.width * 0.52 * grow) * (1 - flatten);
  }

  double get halfHeight => 74 + size.height * 0.62 * t;

  double get crest => edge - bulge;

  Path get path {
    final h = halfHeight;
    return Path()
      ..moveTo(size.width, math.min(0, y - h))
      ..lineTo(edge, math.min(0, y - h))
      ..lineTo(edge, y - h)
      ..cubicTo(edge, y - h * 0.52, crest, y - h * 0.44, crest, y)
      ..cubicTo(crest, y + h * 0.44, edge, y + h * 0.52, edge, y + h)
      ..lineTo(edge, math.max(size.height, y + h))
      ..lineTo(size.width, math.max(size.height, y + h))
      ..close();
  }
}

class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper(this.wave);

  final _Wave wave;

  @override
  Path getClip(Size size) =>
      wave.t >= 1 ? (Path()..addRect(Offset.zero & size)) : wave.path;

  @override
  bool shouldReclip(_WaveClipper old) => true;
}
