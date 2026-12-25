import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One place inside a [MarkerCluster].
class ClusterMarker {
  /// Creates a marker.
  const ClusterMarker({
    required this.offset,
    required this.child,
    required this.label,
    this.onTap,
  });

  /// Position relative to the centre of the cluster, in pixels.
  final Offset offset;

  /// Marker artwork.
  final Widget child;

  /// Accessibility label.
  final String label;

  /// Called when tapped while the cluster is open.
  final VoidCallback? onTap;
}

/// A counted bubble that scatters into the places it stands for.
class MarkerCluster extends StatelessWidget {
  /// Creates a cluster.
  const MarkerCluster({
    super.key,
    required this.markers,
    required this.expanded,
    required this.onExpand,
    this.size = 60,
    this.markerSize = 44,
    this.color,
    this.foregroundColor,
    this.showLinks = true,
    this.bounce = 0.32,
    this.duration = const Duration(milliseconds: 480),
  });

  /// Places in the cluster.
  final List<ClusterMarker> markers;

  /// Whether the places are shown separately.
  final bool expanded;

  /// Called when the bubble is tapped, usually to zoom in.
  final VoidCallback onExpand;

  /// Bubble diameter.
  final double size;

  /// Box of each marker.
  final double markerSize;

  /// Bubble colour. Defaults to primary.
  final Color? color;

  /// Count colour. Defaults to the theme's on-primary.
  final Color? foregroundColor;

  /// Whether thin lines tie the markers to where they came from as they leave.
  final bool showLinks;

  /// Bounce of the springs, from 0 to 1.
  final double bounce;

  /// Perceived duration of the springs.
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = this.color ?? scheme.primary;
    final n = markers.length;
    final reach = markers.fold(
      size / 2,
      (r, m) => math.max(
        r,
        math.max(m.offset.dx.abs(), m.offset.dy.abs()) + markerSize / 2,
      ),
    );
    return SizedBox.square(
      dimension: reach * 2,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (final (i, marker) in markers.indexed)
            SpringBuilder(
              key: ValueKey(i),
              value: expanded ? 1 : 0,
              // Later markers are heavier, so they leave in a ripple.
              spring: SpringDescription.withDurationAndBounce(
                duration: duration * (1 + 0.5 * i / math.max(1, n)),
                bounce: expanded ? bounce : 0,
              ),
              child: Semantics(
                button: marker.onTap != null,
                label: marker.label,
                hidden: !expanded,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: expanded ? marker.onTap : null,
                  child: SizedBox.square(
                    dimension: markerSize,
                    child: marker.child,
                  ),
                ),
              ),
              builder: (context, t, child) => CustomPaint(
                painter: showLinks
                    ? _LinkPainter(marker.offset * t, t, color)
                    : null,
                child: Transform.translate(
                  offset: marker.offset * t,
                  child: Transform.scale(
                    scale: (0.3 + 0.7 * t).clamp(0.0, 2.0),
                    child: Opacity(
                      opacity: (t * 3).clamp(0.0, 1.0),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          SpringBuilder(
            value: expanded ? 0 : 1,
            spring: expanded ? MotionSprings.smooth : MotionSprings.bouncy,
            child: Semantics(
              button: true,
              label: '$n places',
              hidden: expanded,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: expanded,
                onTap: onExpand,
                child: SizedBox.square(
                  dimension: size,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.28),
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(size * 0.11),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$n',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: size * 0.32,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: foregroundColor ?? scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            builder: (context, t, child) => IgnorePointer(
              ignoring: expanded,
              child: Transform.scale(scale: math.max(0, t), child: child),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkPainter extends CustomPainter {
  _LinkPainter(this.end, this.t, this.color);
  final Offset end;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = math.sin(t.clamp(0.0, 1.0) * math.pi);
    if (fade <= 0.01) return;
    final c = size.center(Offset.zero);
    canvas.drawLine(
      c,
      c + end,
      Paint()
        ..strokeWidth = 3 * fade
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.5 * fade),
    );
  }

  @override
  bool shouldRepaint(_LinkPainter old) => old.t != t || old.end != end;
}
