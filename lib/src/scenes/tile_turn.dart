import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/changeover.dart';
import '../core/shading.dart';

/// Turns a scene over in tiles, in a wave from one point.
///
/// Every tile carries its piece of the old scene on the front and of the new
/// one on the back. Give [child] another key to turn them.
class TileTurn extends StatefulWidget {
  /// Creates a wall of tiles over [child].
  const TileTurn({
    super.key,
    required this.child,
    this.origin = Alignment.topLeft,
    this.tile = 60,
    this.spread = 0.6,
    this.backColor = const Color(0xFF101418),
    this.duration = const Duration(milliseconds: 1500),
    this.curve = Curves.easeInOutSine,
    this.onSettled,
  });

  /// The scene. A new key starts a change.
  final Widget child;

  /// Where the wave starts.
  final Alignment origin;

  /// Size of a tile in logical pixels. Adjusted a little to fit evenly.
  final double tile;

  /// Share of the time between the first tile and the last, from 0 to 0.9.
  final double spread;

  /// What is seen between turning tiles.
  final Color backColor;

  /// Length of the change.
  final Duration duration;

  /// Easing of each tile.
  final Curve curve;

  /// Called when the last tile lies flat.
  final VoidCallback? onSettled;

  @override
  State<TileTurn> createState() => _TileTurnState();
}

class _TileTurnState extends ChangeoverState<TileTurn> {
  @override
  Widget childOf(TileTurn widget) => widget.child;

  @override
  Duration get duration => widget.duration;

  @override
  void ended() => widget.onSettled?.call();

  @override
  Widget wrapLeaving(Widget child) => CapturedChild(
    painter: _TilePainter(this, widget, front: true),
    child: child,
  );

  @override
  Widget wrapArriving(Widget child) => CapturedChild(
    painter: _TilePainter(this, widget, front: false),
    child: child,
  );
}

class _TilePainter extends CapturePainter {
  _TilePainter(this.wall, this.config, {required this.front})
    : super(repaint: wall.change);
  final _TileTurnState wall;
  final TileTurn config;
  final bool front;

  @override
  bool get active => wall.changing && wall.change.value < 1;

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final t = wall.change.value;
    if (!front) {
      canvas.drawRect(Offset.zero & size, Paint()..color = config.backColor);
    }
    final columns = math.max(1, (size.width / config.tile).round());
    final rows = math.max(1, (size.height / config.tile).round());
    final w = size.width / columns, h = size.height / rows;
    final from = config.origin.alongSize(size);
    var reach = 1.0;
    for (final corner in [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      size.bottomRight(Offset.zero),
    ]) {
      reach = math.max(reach, (corner - from).distance);
    }
    final spread = config.spread.clamp(0.0, 0.9);
    final sheet = Paint()..filterQuality = FilterQuality.low;
    // Raised tiles are drawn last, so they pass over those that lie flat.
    for (final raised in const [false, true]) {
      for (var row = 0; row < rows; row++) {
        for (var column = 0; column < columns; column++) {
          final centre = Offset((column + 0.5) * w, (row + 0.5) * h);
          final away = centre - from;
          final start = away.distance / reach * spread;
          final u = ((t - start) / (1 - spread)).clamp(0.0, 1.0);
          if ((u < 0.5) != front) continue;
          final up = u > 0 && u < 1;
          if (up != raised) continue;
          final e = config.curve.transform(u);
          // Folds away from the wave: the axis is square to its direction.
          final axis = away.distance < 1 ? math.pi / 4 : away.direction;
          final angle = (front ? e : e - 1) * math.pi;
          final lift = math.sin(e * math.pi);
          final source = Rect.fromLTWH(
            column * w * pixelRatio,
            row * h * pixelRatio,
            w * pixelRatio,
            h * pixelRatio,
          );
          final box = Rect.fromCenter(center: Offset.zero, width: w, height: h);
          canvas
            ..save()
            ..translate(centre.dx, centre.dy);
          if (up) {
            canvas.transform(
              (Matrix4.identity()
                    ..setEntry(3, 2, 0.0022)
                    ..scaleByDouble(1 + 0.12 * lift, 1 + 0.12 * lift, 1, 1)
                    ..rotateZ(axis)
                    ..rotateY(angle)
                    ..rotateZ(-axis))
                  .storage,
            );
          }
          canvas.drawImageRect(
            image,
            source,
            up ? box : box.inflate(0.3),
            sheet,
          );
          if (up) {
            // Darkens as it stands up, and flares once as it passes the light.
            final shine = math.pow(math.max(0, math.sin(e * math.pi * 2)), 6);
            canvas
              ..drawRect(
                box,
                Paint()..color = Color.fromRGBO(6, 10, 20, 0.62 * lift * lift),
              )
              ..drawRect(
                box,
                Paint()..color = Color.fromRGBO(255, 255, 255, 0.28 * shine),
              );
          }
          canvas.restore();
        }
      }
    }
  }
}
