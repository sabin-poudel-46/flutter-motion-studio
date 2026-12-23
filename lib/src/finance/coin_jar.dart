import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A savings jar that coins really fall into.
///
/// Each coin is a body in a small physics simulation, so the pile is different
/// every time and keeps its shape as more arrive.
class CoinJar extends StatefulWidget {
  /// Creates a jar holding [count] coins.
  const CoinJar({
    super.key,
    required this.count,
    this.capacity = 40,
    this.width = 190,
    this.height = 240,
    this.coinColor = const Color(0xFFF2B33D),
    this.glassColor,
    this.gravity = 2400,
    this.bounce = 0.32,
    this.semanticLabel = 'Savings jar',
  });

  /// Coins in the jar. Raising it drops more in; lowering it takes some out.
  final int count;

  /// Coins that fill the jar. Also sets their size.
  final int capacity;

  /// Jar width.
  final double width;

  /// Jar height.
  final double height;

  /// Coin colour.
  final Color coinColor;

  /// Glass outline. Defaults to a faint tone of the text colour.
  final Color? glassColor;

  /// Downward acceleration in pixels per second squared.
  final double gravity;

  /// How lively coins rebound, from 0 to 1.
  final double bounce;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<CoinJar> createState() => _CoinJarState();
}

class _CoinJarState extends State<CoinJar> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final List<_Coin> _coins = [];
  final math.Random _random = math.Random(7);
  Duration _last = Duration.zero;
  double _calm = 0;
  double _nextDrop = 0;
  double _owed = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  double get _radius {
    // Circles pack to about 80% of an area; leave the shoulders free.
    final area = widget.width * widget.height * 0.62;
    return math
        .sqrt(area * 0.8 / (math.max(1, widget.capacity) * math.pi))
        .clamp(5.0, widget.width * 0.16);
  }

  void _spawn() {
    final r = _radius;
    _coins.add(
      _Coin(
        Offset(
          widget.width / 2 + (_random.nextDouble() - 0.5) * widget.width * 0.3,
          -r - 4,
        ),
        r * (0.92 + 0.16 * _random.nextDouble()),
        _random.nextDouble() * math.pi,
      )..velocity = Offset((_random.nextDouble() - 0.5) * 120, 260),
    );
  }

  /// Fills without animation, by running the simulation out of sight.
  void _settleNow() {
    while (_coins.length < widget.count) {
      _spawn();
      for (var i = 0; i < 26; i++) {
        _step(1 / 60);
      }
    }
    for (var i = 0; i < 90; i++) {
      _step(1 / 60);
    }
    for (final coin in _coins) {
      coin.velocity = Offset.zero;
    }
    _frame.value++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _settleNow();
  }

  @override
  void didUpdateWidget(CoinJar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.width != widget.width ||
        oldWidget.height != widget.height ||
        oldWidget.capacity != widget.capacity) {
      _coins.clear();
      _settleNow();
      return;
    }
    if (oldWidget.count == widget.count) return;
    while (_coins.length > math.max(0, widget.count)) {
      // Take from the top of the pile.
      _coins
        ..sort((a, b) => b.position.dy.compareTo(a.position.dy))
        ..removeLast();
    }
    if (Motion.reduced(context)) {
      _settleNow();
      return;
    }
    _wake();
  }

  void _wake() {
    _calm = 0;
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _nextDrop = 0;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _nextDrop -= dt;
    if (_coins.length < widget.count && _nextDrop <= 0) {
      _spawn();
      _nextDrop = 0.11;
      _calm = 0;
    }
    // Fixed steps keep the pile stable whatever the display rate.
    _owed += dt;
    while (_owed >= 1 / 120) {
      _step(1 / 120);
      _owed -= 1 / 120;
    }
    final busy = _coins.any((c) => c.velocity.distance > 9);
    _calm = busy ? 0 : _calm + dt;
    if (_calm > 0.25 && _coins.length >= widget.count) _ticker.stop();
    _frame.value++;
  }

  void _step(double dt) {
    final w = widget.width;
    final h = widget.height;
    final before = [for (final c in _coins) c.position];
    for (final c in _coins) {
      c
        ..velocity = (c.velocity + Offset(0, widget.gravity * dt)) * 0.996
        ..position += c.velocity * dt;
    }
    for (var pass = 0; pass < 5; pass++) {
      for (var i = 0; i < _coins.length; i++) {
        final a = _coins[i];
        for (var j = i + 1; j < _coins.length; j++) {
          final b = _coins[j];
          final gap = b.position - a.position;
          final reach = a.radius + b.radius;
          final d2 = gap.distanceSquared;
          if (d2 >= reach * reach) continue;
          final d = math.sqrt(math.max(d2, 0.0001));
          final push = gap / d * ((reach - d) / 2);
          a.position -= push;
          b.position += push;
        }
        a.position = _contain(a, w, h);
      }
    }
    for (final (i, c) in _coins.indexed) {
      final actual = (c.position - before[i]) / dt;
      // Constraint work shows up as velocity; keep a share of it as bounce.
      final v = c.velocity;
      final stopped = actual.dy < v.dy - 60 && v.dy > 240;
      c
        ..velocity = stopped
            ? Offset(actual.dx * 0.7, -v.dy * widget.bounce)
            : Offset(actual.dx * 0.985, math.min(actual.dy, v.dy))
        ..angle += c.velocity.dx * dt / c.radius;
      // Friction inside a pile stops it from creeping for ever.
      if (c.velocity.distance < 26) c.velocity *= 0.82;
    }
  }

  Offset _contain(_Coin c, double w, double h) {
    const glass = 7.0;
    final r = c.radius + glass;
    var p = c.position;
    if (p.dy > h * 0.2) {
      p = Offset(p.dx.clamp(r, math.max(r, w - r)), p.dy);
    } else {
      p = Offset(p.dx.clamp(w * 0.22 + r - glass, w * 0.78 - r + glass), p.dy);
    }
    final corner = w * 0.2;
    final floor = h - r;
    p = Offset(p.dx, math.min(p.dy, floor));
    // Rounded bottom corners.
    for (final side in const [0, 1]) {
      final cx = side == 0 ? corner : w - corner;
      final outside = side == 0 ? p.dx < cx : p.dx > cx;
      final center = Offset(cx, h - corner);
      if (outside && p.dy > center.dy) {
        final gap = p - center;
        final limit = math.max(1.0, corner - r);
        if (gap.distance > limit) p = center + gap / gap.distance * limit;
      }
    }
    return p;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.semanticLabel,
      value: '${widget.count} of ${widget.capacity}',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.width, widget.height),
          painter: _JarPainter(
            _frame,
            _coins,
            widget.coinColor,
            widget.glassColor ?? scheme.onSurface.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }
}

class _Coin {
  _Coin(this.position, this.radius, this.angle);
  Offset position;
  Offset velocity = Offset.zero;
  final double radius;
  double angle;
}

class _JarPainter extends CustomPainter {
  _JarPainter(Listenable frame, this.coins, this.color, this.glass)
    : super(repaint: frame);

  final List<_Coin> coins;
  final Color color;
  final Color glass;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final jar = Path()
      ..moveTo(w * 0.22, h * 0.05)
      ..lineTo(w * 0.22, h * 0.1)
      ..cubicTo(w * 0.22, h * 0.17, 3, h * 0.16, 3, h * 0.27)
      ..lineTo(3, h - w * 0.2)
      ..arcToPoint(
        Offset(w * 0.2, h - 3),
        radius: Radius.circular(w * 0.19),
        clockwise: false,
      )
      ..lineTo(w * 0.8, h - 3)
      ..arcToPoint(
        Offset(w - 3, h - w * 0.2),
        radius: Radius.circular(w * 0.19),
        clockwise: false,
      )
      ..lineTo(w - 3, h * 0.27)
      ..cubicTo(w - 3, h * 0.16, w * 0.78, h * 0.17, w * 0.78, h * 0.1)
      ..lineTo(w * 0.78, h * 0.05);
    canvas.drawPath(jar, Paint()..color = Colors.white.withValues(alpha: 0.35));

    final edge = Paint()..color = Color.lerp(color, Colors.black, 0.24)!;
    final face = Paint()..color = color;
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.65);
    final mark = Paint()
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(color, Colors.black, 0.32)!;
    for (final c in coins) {
      final r = c.radius;
      canvas
        ..drawCircle(c.position, r, edge)
        ..drawCircle(c.position, r * 0.8, face)
        ..drawArc(
          Rect.fromCircle(center: c.position, radius: r * 0.62),
          -2.6,
          1,
          false,
          shine..strokeWidth = r * 0.13,
        );
      // A stroke across the face makes the roll visible.
      final dir = Offset.fromDirection(c.angle, r * 0.3);
      canvas.drawLine(
        c.position - dir,
        c.position + dir,
        mark..strokeWidth = r * 0.2,
      );
    }

    canvas
      ..drawPath(
        jar,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = glass,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(w * 0.17, 0, w * 0.83, h * 0.05),
          const Radius.circular(6),
        ),
        Paint()..color = glass,
      )
      ..drawLine(
        Offset(w * 0.11, h * 0.34),
        Offset(w * 0.11, h * 0.66),
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.5),
      );
  }

  @override
  bool shouldRepaint(_JarPainter old) =>
      old.color != color || old.glass != glass || old.coins != coins;
}
