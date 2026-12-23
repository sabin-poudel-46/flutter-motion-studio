import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Where a transfer stands.
enum TransferPhase {
  /// Nothing has been sent.
  idle,

  /// Money is on its way. Loops until the phase changes.
  sending,

  /// It arrived.
  success,

  /// It was returned.
  failed,
}

/// Two parties joined by a line along which money visibly travels.
///
/// This is feedback only: set [phase] from the real result of your request.
class TransferFlow extends StatefulWidget {
  /// Creates a transfer visual.
  const TransferFlow({
    super.key,
    required this.phase,
    required this.from,
    required this.to,
    this.height = 132,
    this.partySize = 72,
    this.coins = 3,
    this.arc = 34,
    this.color,
    this.successColor = const Color(0xFF178A54),
    this.failureColor = const Color(0xFFC62F3B),
    this.period = const Duration(milliseconds: 1500),
    this.resolveDuration = const Duration(milliseconds: 900),
    this.onResolved,
    this.labels = const {
      TransferPhase.idle: 'Ready to send',
      TransferPhase.sending: 'Sending',
      TransferPhase.success: 'Sent',
      TransferPhase.failed: 'Transfer failed',
    },
  });

  /// Current state.
  final TransferPhase phase;

  /// Sender, usually an avatar or a bank logo.
  final Widget from;

  /// Recipient.
  final Widget to;

  /// Total height.
  final double height;

  /// Diameter of each party.
  final double partySize;

  /// Coins in the air at once.
  final int coins;

  /// How far the path bows upward.
  final double arc;

  /// Colour of the path and coins. Defaults to primary.
  final Color? color;

  /// Colour once the money has arrived.
  final Color successColor;

  /// Colour when it did not.
  final Color failureColor;

  /// Time for one coin to cross.
  final Duration period;

  /// Length of the closing sequence.
  final Duration resolveDuration;

  /// Called when the closing sequence has finished.
  final VoidCallback? onResolved;

  /// Announced to screen readers for each phase.
  final Map<TransferPhase, String> labels;

  @override
  State<TransferFlow> createState() => _TransferFlowState();
}

class _TransferFlowState extends State<TransferFlow>
    with TickerProviderStateMixin {
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: widget.period,
  );
  late final AnimationController _resolve =
      AnimationController(vsync: this, duration: widget.resolveDuration)
        ..addStatusListener((s) {
          if (s.isCompleted) Motion.report(widget.onResolved);
        });
  bool _started = false;

  bool get _done =>
      widget.phase == TransferPhase.success ||
      widget.phase == TransferPhase.failed;

  void _sync() {
    if (widget.phase == TransferPhase.sending) {
      _resolve.value = 0;
      Motion.loop(context, _flow, rest: 0.5);
    } else {
      _flow.stop();
      if (_done) {
        Motion.play(context, _resolve);
      } else {
        _resolve.value = 0;
        _flow.value = 0;
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _sync();
  }

  @override
  void didUpdateWidget(TransferFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _flow.duration = widget.period;
    _resolve.duration = widget.resolveDuration;
    if (oldWidget.phase != widget.phase) _sync();
  }

  @override
  void dispose() {
    _flow.dispose();
    _resolve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final result = widget.phase == TransferPhase.failed
        ? widget.failureColor
        : widget.successColor;
    Widget party(Widget child, {required bool receiver}) => AnimatedBuilder(
      animation: _resolve,
      child: SizedBox.square(
        dimension: widget.partySize,
        child: ClipOval(child: child),
      ),
      builder: (context, child) {
        // Whoever ends up with the money takes the last coin with a nod.
        final wins = receiver == (widget.phase == TransferPhase.success);
        final t = const Interval(0.3, 0.8).transform(_resolve.value);
        final bump = _done && wins
            ? math.sin(t * math.pi * 3) * math.exp(-3 * t) * 0.16
            : 0.0;
        return Transform.scale(scale: 1 + bump, child: child);
      },
    );
    return Semantics(
      label: widget.labels[widget.phase],
      liveRegion: true,
      excludeSemantics: true,
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FlowPainter(
                    flow: _flow,
                    resolve: _resolve,
                    phase: widget.phase,
                    party: widget.partySize,
                    coins: widget.coins,
                    arc: widget.arc,
                    color: widget.color ?? scheme.primary,
                    result: result,
                    track: scheme.onSurface.withValues(alpha: 0.16),
                    paper: scheme.surface,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: party(widget.from, receiver: false),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: party(widget.to, receiver: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  _FlowPainter({
    required this.flow,
    required this.resolve,
    required this.phase,
    required this.party,
    required this.coins,
    required this.arc,
    required this.color,
    required this.result,
    required this.track,
    required this.paper,
  }) : super(repaint: Listenable.merge([flow, resolve]));

  final Animation<double> flow;
  final Animation<double> resolve;
  final TransferPhase phase;
  final double party;
  final int coins;
  final double arc;
  final Color color;
  final Color result;
  final Color track;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final a = Offset(party + 8, y);
    final b = Offset(size.width - party - 8, y);
    if (b.dx <= a.dx) return;
    final control = Offset(size.width / 2, y - arc * 2);
    Offset at(double t) =>
        Offset.lerp(Offset.lerp(a, control, t), Offset.lerp(control, b, t), t)!;
    Path span(double from, double to) {
      final path = Path()..moveTo(at(from).dx, at(from).dy);
      for (var i = 1; i <= 24; i++) {
        final p = at(from + (to - from) * i / 24);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    final done =
        phase == TransferPhase.success || phase == TransferPhase.failed;
    final r = done ? resolve.value : 0.0;
    final failed = phase == TransferPhase.failed;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;

    // Dotted guide.
    final dots = ((b.dx - a.dx) / 11).floor();
    for (var i = 0; i <= dots; i++) {
      final t = i / dots;
      // The guide parts in the middle when a transfer fails.
      final gap = failed ? (1 - (t - 0.5).abs() * 5).clamp(0.0, 1.0) * r : 0.0;
      canvas.drawCircle(
        at(t) + Offset(0, 10 * gap),
        1.6,
        Paint()..color = track.withValues(alpha: track.a * (1 - gap)),
      );
    }

    if (phase == TransferPhase.sending) {
      for (var i = 0; i < coins; i++) {
        final raw = (flow.value + i / coins) % 1.0;
        final t = Curves.easeInOutSine.transform(raw);
        final edge = math.sin(raw * math.pi);
        _coin(
          canvas,
          at(t),
          9 * (0.35 + 0.65 * math.min(1, edge * 2.2)),
          raw * math.pi * 3,
          color,
          math.min(1, edge * 4),
        );
      }
    }

    if (!done) return;
    final draw = const Interval(0, 0.45, curve: Curves.easeInOut).transform(r);
    if (failed) {
      // Out to the middle, then back where it came from.
      final reach = 0.5 * math.sin(draw * math.pi);
      canvas.drawPath(span(0, 0.44 * draw), line..color = result);
      if (draw < 1) {
        _coin(canvas, at(reach), 9, draw * math.pi * 4, result, 1);
      }
    } else {
      canvas.drawPath(span(0, draw), line..color = result);
      if (draw < 1) _coin(canvas, at(draw), 9, draw * math.pi * 4, result, 1);
    }

    final seal = const Interval(
      0.45,
      1,
      curve: SpringCurve(damping: 0.5),
    ).transform(r);
    if (seal <= 0) return;
    final c = at(0.5);
    canvas
      ..drawCircle(c, 19 * seal, Paint()..color = paper)
      ..drawCircle(c, 15 * seal, Paint()..color = result);
    final mark = const Interval(0.6, 0.85, curve: Curves.easeOut).transform(r);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = paper;
    final glyph = failed
        ? (Path()
            ..moveTo(c.dx - 4.5, c.dy - 4.5)
            ..lineTo(c.dx + 4.5, c.dy + 4.5)
            ..moveTo(c.dx + 4.5, c.dy - 4.5)
            ..lineTo(c.dx - 4.5, c.dy + 4.5))
        : (Path()
            ..moveTo(c.dx - 6, c.dy + 0.5)
            ..lineTo(c.dx - 1.6, c.dy + 4.8)
            ..lineTo(c.dx + 6.2, c.dy - 4.4));
    for (final metric in glyph.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * mark), stroke);
    }
  }

  /// A coin seen spinning on its vertical axis.
  void _coin(
    Canvas canvas,
    Offset c,
    double r,
    double spin,
    Color color,
    double alpha,
  ) {
    final w = math.max(0.22, math.cos(spin).abs());
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: c + Offset(1.4 * (1 - w), 0),
          width: r * 2 * w + 1.5,
          height: r * 2,
        ),
        Paint()
          ..color = Color.lerp(
            color,
            Colors.black,
            0.3,
          )!.withValues(alpha: alpha),
      )
      ..drawOval(
        Rect.fromCenter(center: c, width: r * 2 * w, height: r * 2),
        Paint()..color = color.withValues(alpha: alpha),
      )
      ..drawOval(
        Rect.fromCenter(center: c, width: r * 1.15 * w, height: r * 1.15),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.75 * alpha),
      );
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.phase != phase ||
      old.color != color ||
      old.result != result ||
      old.arc != arc ||
      old.coins != coins ||
      old.party != party;
}
