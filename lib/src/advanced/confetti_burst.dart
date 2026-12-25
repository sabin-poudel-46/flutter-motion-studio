import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Fires a [ConfettiBurst].
class ConfettiController extends ChangeNotifier {
  /// Creates a controller. Dispose it when you are done.
  ConfettiController();

  int _shots = 0;

  /// Launches a new burst.
  void fire() {
    _shots++;
    notifyListeners();
  }
}

/// Paper confetti with real ballistics: launch, drag, flutter and fall.
///
/// Each piece's position is a function of time, so nothing is allocated per
/// frame and a paused burst can be scrubbed.
class ConfettiBurst extends StatefulWidget {
  /// Creates a confetti layer over [child].
  const ConfettiBurst({
    super.key,
    required this.controller,
    this.child,
    this.count = 90,
    this.colors = const [
      Color(0xFFF0442E),
      Color(0xFFFFB02E),
      Color(0xFF2FA36B),
      Color(0xFF3657E0),
      Color(0xFFE77BB4),
    ],
    this.origin = Alignment.center,
    this.direction = -math.pi / 2,
    this.spread = 1.5,
    this.power = 620,
    this.gravity = 760,
    this.pieceSize = 9,
    this.duration = const Duration(milliseconds: 2800),
  });

  /// Triggers bursts.
  final ConfettiController controller;

  /// Content underneath.
  final Widget? child;

  /// Pieces per burst.
  final int count;

  /// Paper colours.
  final List<Color> colors;

  /// Launch point.
  final Alignment origin;

  /// Launch angle in radians. Up by default.
  final double direction;

  /// Width of the launch cone in radians.
  final double spread;

  /// Launch speed in logical pixels per second.
  final double power;

  /// Downward acceleration.
  final double gravity;

  /// Length of a piece.
  final double pieceSize;

  /// Lifetime of a burst.
  final Duration duration;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with MotionTickers {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  List<_Piece> _pieces = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_fire);
  }

  @override
  void didUpdateWidget(ConfettiBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    _time.duration = widget.duration;
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_fire);
      widget.controller.addListener(_fire);
    }
  }

  void _fire() {
    // Purely celebratory, so reduced motion skips it altogether.
    if (Motion.reduced(context)) return;
    final random = math.Random(widget.controller._shots);
    setState(() {
      _pieces = [
        for (var i = 0; i < widget.count; i++) _Piece.random(random, widget, i),
      ];
    });
    _time.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_fire);
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      ?widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ConfettiPainter(_time, _pieces, widget),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Piece {
  _Piece.random(math.Random r, ConfettiBurst config, int i)
    : velocity = Offset.fromDirection(
        config.direction + (r.nextDouble() - 0.5) * config.spread,
        config.power * (0.45 + 0.75 * r.nextDouble()),
      ),
      color = config.colors[i % config.colors.length],
      size = config.pieceSize * (0.65 + 0.7 * r.nextDouble()),
      spin = (r.nextDouble() - 0.5) * 14,
      tumble = 5 + r.nextDouble() * 9,
      phase = r.nextDouble() * math.pi * 2,
      sway = 6 + r.nextDouble() * 16,
      shape = i % 3;

  final Offset velocity;
  final Color color;
  final double size;
  final double spin;
  final double tumble;
  final double phase;
  final double sway;
  final int shape;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.time, this.pieces, this.config) : super(repaint: time);

  final AnimationController time;
  final List<_Piece> pieces;
  final ConfettiBurst config;

  static const _drag = 2.3;

  @override
  void paint(Canvas canvas, Size size) {
    if (!time.isAnimating && time.value == 0 || time.value == 1) return;
    final t = time.value * config.duration.inMicroseconds / 1e6;
    final origin = config.origin.alongSize(size);
    // Closed-form motion under linear drag, with terminal fall speed.
    final decay = (1 - math.exp(-_drag * t)) / _drag;
    final fall = config.gravity / _drag * (t - decay);
    final fade = 1 - const Interval(0.72, 1).transform(time.value);
    final paint = Paint();
    for (final piece in pieces) {
      final flutter = math.min(1.0, t * 1.4);
      final position =
          origin +
          piece.velocity * decay +
          Offset(
            math.sin(t * piece.tumble * 0.6 + piece.phase) *
                piece.sway *
                flutter,
            fall * (0.45 + 0.3 * (piece.size / config.pieceSize)),
          );
      if (position.dy > size.height + 30) continue;
      final face = math.cos(t * piece.tumble + piece.phase);
      paint.color = Color.lerp(
        piece.color,
        const Color(0xFF000000),
        face < 0 ? 0.18 : 0,
      )!.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(position.dx, position.dy)
        ..rotate(piece.phase + piece.spin * decay * 1.6)
        ..scale(1, face);
      switch (piece.shape) {
        case 0:
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: piece.size,
              height: piece.size * 0.6,
            ),
            paint,
          );
        case 1:
          canvas.drawCircle(Offset.zero, piece.size * 0.38, paint);
        default:
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: piece.size * 1.5,
              height: piece.size * 0.28,
            ),
            paint,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.pieces != pieces || old.config != config;
}
