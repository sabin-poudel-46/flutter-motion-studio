import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Audio spectrum whose bars jump with the sound and whose caps fall after it.
///
/// Feed it levels as often as you have them; it smooths between updates and
/// goes to sleep when everything has settled.
class SpectrumBars extends StatefulWidget {
  /// Creates a spectrum.
  const SpectrumBars({
    super.key,
    required this.levels,
    this.height = 150,
    this.gap = 5,
    this.colors = const [Color(0xFFFF5D73), Color(0xFFFFB35C)],
    this.capColor,
    this.showCaps = true,
    this.release = 0.22,
    this.capGravity = 1.6,
    this.minimum = 0.03,
  });

  /// One level per bar, from 0 to 1.
  final List<double> levels;

  /// Height at full level.
  final double height;

  /// Space between bars.
  final double gap;

  /// Gradient from the foot of the bars to the top.
  final List<Color> colors;

  /// Cap colour. Defaults to the theme's text colour.
  final Color? capColor;

  /// Whether to show falling peak caps.
  final bool showCaps;

  /// Seconds a bar takes to fall most of the way. Rising is nearly instant.
  final double release;

  /// How fast caps accelerate downward, in bar heights per second squared.
  final double capGravity;

  /// Smallest bar, as a share of the height.
  final double minimum;

  @override
  State<SpectrumBars> createState() => _SpectrumBarsState();
}

class _SpectrumBarsState extends State<SpectrumBars>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  List<double> _bars = [];
  List<double> _caps = [];
  List<double> _fall = [];
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _resize();
  }

  void _resize() {
    final n = widget.levels.length;
    List<double> fit(List<double> old) => [
      for (var i = 0; i < n; i++) i < old.length ? old[i] : 0,
    ];
    _bars = fit(_bars);
    _caps = fit(_caps);
    _fall = fit(_fall);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wake();
  }

  @override
  void didUpdateWidget(SpectrumBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_bars.length != widget.levels.length) _resize();
    _wake();
  }

  void _wake() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      _bars = [for (final l in widget.levels) l.clamp(0.0, 1.0)];
      _caps = [..._bars];
      _frame.value++;
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    var moving = false;
    for (var i = 0; i < _bars.length; i++) {
      final target = widget.levels[i].clamp(0.0, 1.0);
      final tau = target > _bars[i] ? 0.035 : math.max(0.01, widget.release);
      _bars[i] += (target - _bars[i]) * (1 - math.exp(-dt / tau));
      if (_bars[i] >= _caps[i]) {
        _caps[i] = _bars[i];
        _fall[i] = 0;
      } else {
        // Caps hang for an instant because they start from rest.
        _fall[i] += widget.capGravity * dt;
        _caps[i] = math.max(_bars[i], _caps[i] - _fall[i] * dt);
      }
      moving |=
          (target - _bars[i]).abs() > 0.002 || _caps[i] - _bars[i] > 0.002;
    }
    if (!moving) _ticker.stop();
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.fromHeight(widget.height),
        painter: _SpectrumPainter(
          _frame,
          this,
          widget,
          widget.capColor ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}

class _SpectrumPainter extends CustomPainter {
  _SpectrumPainter(Listenable frame, this.state, this.config, this.cap)
    : super(repaint: frame);

  final _SpectrumBarsState state;
  final SpectrumBars config;
  final Color cap;

  @override
  void paint(Canvas canvas, Size size) {
    final n = state._bars.length;
    if (n == 0) return;
    final w = math.max(1.0, (size.width - config.gap * (n - 1)) / n);
    const capHeight = 4.0;
    final room = size.height - capHeight - 4;
    final bounds = Offset.zero & size;
    final fill = Paint();
    if (config.colors.length > 1) {
      // One gradient across all bars: colour means loudness, not position.
      fill.shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: config.colors,
      ).createShader(bounds);
    } else if (config.colors.isNotEmpty) {
      fill.color = config.colors.first;
    }
    final bars = Path();
    final caps = Path();
    final r = Radius.circular(math.min(w / 2, 7));
    for (var i = 0; i < n; i++) {
      final x = i * (w + config.gap);
      final h = room * math.max(config.minimum, state._bars[i]);
      bars.addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h, w, h), r),
      );
      final y =
          size.height -
          room * math.max(config.minimum, state._caps[i]) -
          capHeight -
          3;
      caps.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, capHeight),
          const Radius.circular(2),
        ),
      );
    }
    canvas.drawPath(bars, fill);
    if (config.showCaps) canvas.drawPath(caps, Paint()..color = cap);
  }

  @override
  bool shouldRepaint(_SpectrumPainter old) =>
      old.config != config || old.cap != cap;
}
