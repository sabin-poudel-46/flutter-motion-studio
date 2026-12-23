import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A folder that leans open to receive whatever is added to it.
class FolderDrop extends StatefulWidget {
  /// Creates a folder.
  const FolderDrop({
    super.key,
    required this.items,
    this.label,
    this.width = 190,
    this.color = const Color(0xFFE0A54A),
    this.itemSize = const Size(78, 108),
    this.dropFrom = 150,
    this.duration = const Duration(milliseconds: 1050),
    this.onReceived,
    this.semanticLabel = 'Folder',
  });

  /// Contents, oldest first. Adding one at the end drops it in; removing the
  /// last one lifts it out.
  final List<Widget> items;

  /// Shown on the front.
  final Widget? label;

  /// Folder width. Its height follows.
  final double width;

  /// Folder colour.
  final Color color;

  /// Size of each item.
  final Size itemSize;

  /// Height above the folder from which an item falls.
  final double dropFrom;

  /// Time from opening to closed again.
  final Duration duration;

  /// Called when a dropped item has landed.
  final VoidCallback? onReceived;

  /// Accessibility label. The number of items is added to it.
  final String semanticLabel;

  @override
  State<FolderDrop> createState() => _FolderDropState();
}

class _FolderDropState extends State<FolderDrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _go =
      AnimationController(vsync: this, duration: widget.duration, value: 1)
        ..addStatusListener((s) {
          if (s.isCompleted && _arriving) {
            _arriving = false;
            Motion.report(widget.onReceived);
          }
          if (s.isDismissed && _leaving != null) {
            setState(() {
              _leaving = null;
              _go.value = 1;
            });
          }
        });

  // The item on its way out, kept because the parent has already let it go.
  Widget? _leaving;
  bool _arriving = false;

  @override
  void didUpdateWidget(FolderDrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _go.duration = widget.duration;
    final now = widget.items.length;
    final was = oldWidget.items.length;
    if (now == was) return;
    if (Motion.reduced(context)) {
      _leaving = null;
      _arriving = false;
      _go.value = 1;
      if (now > was) Motion.report(widget.onReceived);
    } else if (now > was) {
      _leaving = null;
      _arriving = true;
      _go.forward(from: 0);
    } else {
      _arriving = false;
      _leaving = oldWidget.items.last;
      _go.animateBack(0, duration: widget.duration * 0.7, curve: Curves.linear);
    }
  }

  @override
  void dispose() {
    _go.dispose();
    super.dispose();
  }

  static double _part(double t, double a, double b, Curve curve) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = w * 0.7;
    final item = widget.itemSize;
    // Room above the folder where contents peek out.
    final peek = item.height * 0.3;
    final top = widget.dropFrom;
    final kept = widget.items;
    final moving = _leaving ?? (kept.isEmpty ? null : kept.last);
    final still = _leaving == null && kept.isNotEmpty
        ? kept.sublist(0, kept.length - 1)
        : kept;
    final first = math.max(0, still.length - 2);
    final n = widget.items.length;

    Widget slip(Widget child, int index, {double lift = 0, double fade = 1}) {
      final lean = const [-5.0, 4.0, -2.0, 6.0][index % 4];
      return Positioned(
        left: (w - item.width) / 2 + const [-20.0, 16.0, -2.0, 24.0][index % 4],
        top: top + h * 0.12 - peek * 0.55 - lift,
        width: item.width,
        height: item.height,
        child: Opacity(
          opacity: fade,
          child: Transform.rotate(
            angle: (lean + lift * 0.05) * math.pi / 180,
            child: child,
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: '${widget.semanticLabel}, $n ${n == 1 ? 'item' : 'items'}',
      child: SizedBox(
        width: w,
        height: top + h + 6,
        child: AnimatedBuilder(
          animation: _go,
          builder: (context, _) {
            final t = _go.value;
            // Opens, takes the item, and shuts with a small nod.
            final open =
                _part(t, 0, 0.26, MotionCurves.enter) -
                _part(t, 0.58, 1, const SpringCurve(damping: 0.45));
            final fall = _part(t, 0.12, 0.64, Curves.easeInOutCubic);
            final squash = math.sin(
              _part(t, 0.56, 0.86, Curves.easeOut) * math.pi,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: top,
                  width: w,
                  height: h,
                  child: CustomPaint(
                    painter: _FolderPainter(widget.color, back: true),
                  ),
                ),
                for (var i = first; i < still.length; i++) slip(still[i], i),
                if (moving != null)
                  slip(
                    moving,
                    still.length,
                    lift: (1 - fall) * (top - peek * 0.45),
                    fade: _part(t, 0.06, 0.22, Curves.linear),
                  ),
                Positioned(
                  left: 0,
                  top: top + h * 0.2,
                  width: w,
                  height: h * 0.8,
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0022)
                      ..rotateX(-0.12 - 0.55 * open)
                      ..scaleByDouble(1, 1 - squash * 0.03, 1, 1),
                    child: CustomPaint(
                      painter: _FolderPainter(widget.color, back: false),
                      child: Center(child: widget.label),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FolderPainter extends CustomPainter {
  _FolderPainter(this.color, {required this.back});
  final Color color;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.width * 0.06);
    if (back) {
      final deep = Paint()..color = Color.lerp(color, Colors.black, 0.24)!;
      final tab = size.width * 0.4;
      final y = size.height * 0.1;
      canvas.drawPath(
        Path()
          ..addRRect(RRect.fromLTRBR(0, y, size.width, size.height, r))
          ..moveTo(0, y + r.y)
          ..lineTo(0, r.y)
          ..arcToPoint(Offset(r.x, 0), radius: r)
          ..lineTo(tab - y, 0)
          ..quadraticBezierTo(tab, 0, tab + y * 0.6, y)
          ..lineTo(tab + y * 0.6, y + r.y)
          ..close(),
        deep,
      );
      return;
    }
    final face = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas
      ..drawShadow(Path()..addRRect(face), Colors.black54, 3, false)
      ..drawRRect(face, Paint()..color = color)
      ..drawLine(
        Offset(r.x, 1),
        Offset(size.width - r.x, 1),
        Paint()
          ..color = Color.lerp(color, Colors.white, 0.45)!
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_FolderPainter old) =>
      old.color != color || old.back != back;
}
