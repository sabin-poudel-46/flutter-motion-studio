import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/changeover.dart';

/// Changes scenes behind the closing blades of a camera iris.
///
/// Give [child] another key and the blades swing shut on a point, the scene is
/// swapped in the dark, and they open again.
class IrisShutter extends StatefulWidget {
  /// Creates an iris over [child].
  const IrisShutter({
    super.key,
    required this.child,
    this.focus = Alignment.center,
    this.blades = 8,
    this.color = const Color(0xFF23262E),
    this.edgeColor = const Color(0xFFE9B872),
    this.twist = 1.1,
    this.duration = const Duration(milliseconds: 1500),
    this.onSettled,
  }) : assert(blades > 2, 'an iris needs at least three blades');

  /// The scene. A new key starts a change.
  final Widget child;

  /// The point the blades close on.
  final Alignment focus;

  /// Number of blades.
  final int blades;

  /// Colour of the blades.
  final Color color;

  /// Colour of the light along their edges.
  final Color edgeColor;

  /// How far they turn while closing, in radians.
  final double twist;

  /// Length of closing and opening together.
  final Duration duration;

  /// Called when the new scene is fully open.
  final VoidCallback? onSettled;

  @override
  State<IrisShutter> createState() => _IrisShutterState();
}

class _IrisShutterState extends ChangeoverState<IrisShutter> {
  static const _shut = 0.46, _open = 0.54;

  @override
  Widget childOf(IrisShutter widget) => widget.child;

  @override
  Duration get duration => widget.duration;

  @override
  void ended() => widget.onSettled?.call();

  Widget _scene(Widget child, {required bool leaving}) => AnimatedBuilder(
    animation: change,
    child: child,
    builder: (context, child) {
      final t = change.value;
      final seen = leaving ? t < 0.5 : t >= 0.5;
      // The lens breathes: the old scene is drawn in, the new one settles back.
      final zoom = leaving
          ? 1 + 0.1 * Curves.easeIn.transform((t / 0.5).clamp(0, 1))
          : 1.1 -
                0.1 *
                    Curves.easeOutCubic.transform(((t - 0.5) * 2).clamp(0, 1));
      return Visibility.maintain(
        visible: seen,
        child: ClipRect(
          child: Transform.scale(
            scale: zoom,
            alignment: widget.focus,
            child: child,
          ),
        ),
      );
    },
  );

  @override
  Widget wrapLeaving(Widget child) => _scene(child, leaving: true);

  @override
  Widget wrapArriving(Widget child) => _scene(child, leaving: false);

  @override
  Widget overlay() => RepaintBoundary(
    child: CustomPaint(painter: _IrisPainter(change, widget)),
  );
}

class _IrisPainter extends CustomPainter {
  _IrisPainter(this.change, this.config) : super(repaint: change);
  final Animation<double> change;
  final IrisShutter config;

  @override
  void paint(Canvas canvas, Size size) {
    final t = change.value;
    if (t <= 0 || t >= 1) return;
    final closing = t < 0.5;
    final gone = closing
        ? const Cubic(
            0.5,
            0,
            0.3,
            1,
          ).transform((t / _IrisShutterState._shut).clamp(0, 1))
        : 1 -
              const Cubic(0.6, 0, 0.2, 1).transform(
                ((t - _IrisShutterState._open) / (1 - _IrisShutterState._open))
                    .clamp(0, 1),
              );
    final c = config.focus.alongSize(size);
    var reach = 0.0;
    for (final corner in [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      size.bottomRight(Offset.zero),
    ]) {
      reach = math.max(reach, (corner - c).distance);
    }
    final n = config.blades;
    // Wide enough that the polygon clears every corner when open.
    final hole = reach / math.cos(math.pi / n) * 1.02 * (1 - gone);
    final far = reach * 3;
    final spin = config.twist * gone + (closing ? 0 : -config.twist * 0.3);
    Offset corner(int i) =>
        c + Offset.fromDirection(spin + i * math.pi * 2 / n, hole);
    Offset way(int i) =>
        Offset.fromDirection(spin + (i + 0.5) * math.pi * 2 / n + math.pi / 2);
    canvas.clipRect(Offset.zero & size);
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final edges = <(Offset, Offset, double)>[];
    for (var i = 0; i < n; i++) {
      final a = corner(i);
      final along = way(i), before = way(i - 1);
      final blade = Path()
        ..addPolygon([
          a,
          a + along * far,
          a + (along + before) * far,
          a + before * far,
        ], true);
      // Every blade catches the light at its own angle, darkest where it slips
      // under its neighbour.
      final lit = 0.5 + 0.5 * math.cos(spin + i * math.pi * 2 / n + 2.2);
      final face = Color.lerp(
        config.color,
        const Color(0xFFFFFFFF),
        0.2 * lit,
      )!;
      final deep = Color.lerp(config.color, const Color(0xFF000000), 0.55)!;
      final out = Offset(along.dy, -along.dx);
      canvas
        ..drawPath(
          blade,
          Paint()
            ..isAntiAlias = false
            ..shader = ui.Gradient.linear(
              a,
              a + out * reach * 1.1,
              [Color.lerp(face, const Color(0xFFFFFFFF), 0.1)!, face, deep],
              const [0, 0.12, 1],
            ),
        )
        // A blade throws a thin shadow on the one it lies on.
        ..drawLine(
          a + out * 3,
          a + out * 3 + along * far,
          Paint()
            ..strokeWidth = 10
            ..color = const Color(0x66000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      edges.add((a, along, lit));
    }
    for (final (a, along, lit) in edges) {
      canvas.drawLine(
        a,
        a + along * far,
        light
          ..color = config.edgeColor.withValues(alpha: 0.3 + 0.65 * lit * lit),
      );
    }
  }

  @override
  bool shouldRepaint(_IrisPainter old) => old.config != config;
}
