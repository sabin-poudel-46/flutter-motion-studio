import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// One subject on a [TopicBubbles] field.
class Topic {
  /// Creates a topic.
  const Topic(this.label, this.color, {this.weight = 1});

  /// Name shown in the bubble.
  final String label;

  /// Colour when chosen.
  final Color color;

  /// Relative size.
  final double weight;
}

/// Subjects as a huddle of bubbles. Choosing one makes it swell and shoulder
/// the others aside.
class TopicBubbles extends StatefulWidget {
  /// Creates a field of bubbles.
  const TopicBubbles({
    super.key,
    required this.topics,
    required this.selected,
    required this.onToggle,
    this.height = 320,
    this.radius = 40,
    this.growth = 1.28,
    this.gap = 5,
    this.idleColor,
    this.textStyle,
  }) : assert(growth >= 1);

  /// Topics on offer.
  final List<Topic> topics;

  /// Indexes of the chosen topics.
  final Set<int> selected;

  /// Called with a tapped topic.
  final ValueChanged<int> onToggle;

  /// Height of the field.
  final double height;

  /// Radius of a topic of weight 1.
  final double radius;

  /// How much a chosen bubble swells.
  final double growth;

  /// Space between bubbles.
  final double gap;

  /// Colour of bubbles not chosen.
  final Color? idleColor;

  /// Label style.
  final TextStyle? textStyle;

  @override
  State<TopicBubbles> createState() => _TopicBubblesState();
}

class _TopicBubblesState extends State<TopicBubbles>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  List<Offset> _at = [];
  List<Offset> _speed = [];
  List<double> _size = [];
  List<double> _swell = [];
  Size _field = Size.zero;
  Duration _last = Duration.zero;
  double _owed = 0;
  double _since = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  double _goal(int i) =>
      widget.radius *
      widget.topics[i].weight *
      (widget.selected.contains(i) ? widget.growth : 1);

  void _place(Size field) {
    if (field == _field && _at.length == widget.topics.length) return;
    final fresh = _at.length != widget.topics.length;
    _field = field;
    if (fresh) {
      // A sunflower spiral is a fair first guess at a packed circle.
      _at = [
        for (var i = 0; i < widget.topics.length; i++)
          Offset.fromDirection(
                i * 2.399963,
                widget.radius * 1.5 * math.sqrt(i),
              ) +
              field.center(Offset.zero),
      ];
      _speed = List.filled(_at.length, Offset.zero, growable: true);
      _size = [for (var i = 0; i < _at.length; i++) _goal(i)];
      _swell = List.filled(_at.length, 0, growable: true);
    }
    _settle();
  }

  void _settle() {
    for (var i = 0; i < _at.length; i++) {
      _size[i] = _goal(i);
      _swell[i] = 0;
    }
    for (var i = 0; i < 700; i++) {
      _step(1 / 120);
    }
    _speed.fillRange(0, _speed.length, Offset.zero);
  }

  @override
  void didUpdateWidget(TopicBubbles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_at.length != widget.topics.length || _field.isEmpty) return;
    var moved = false;
    for (var i = 0; i < _at.length; i++) {
      moved |= (_goal(i) - _size[i]).abs() > 0.1;
    }
    moved |= oldWidget.gap != widget.gap;
    if (!moved) return;
    if (Motion.reduced(context)) {
      _ticker.stop();
      _settle();
      return;
    }
    _since = 0;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    _owed += dt;
    _since += dt;
    final before = [..._at];
    while (_owed >= 1 / 120) {
      _step(1 / 120);
      _owed -= 1 / 120;
    }
    var most = 0.0;
    for (var i = 0; i < _at.length; i++) {
      most = math.max(most, (_at[i] - before[i]).distance);
      most = math.max(most, _swell[i].abs() * 0.016);
    }
    // A packed huddle never stands perfectly still, so give up on perfection.
    if (_since > 0.4 && (most < 0.06 || _since > 2.6)) _ticker.stop();
    _frame.value++;
  }

  void _step(double dt) {
    final centre = _field.center(Offset.zero);
    // Squeezed to the shape of the field, so a wide one makes a wide huddle.
    final squash = _field.width / math.max(1, _field.height);
    for (var i = 0; i < _at.length; i++) {
      _swell[i] += ((_goal(i) - _size[i]) * 260 - _swell[i] * 19) * dt;
      _size[i] += _swell[i] * dt;
      final pull = centre - _at[i];
      _speed[i] +=
          Offset(pull.dx / math.max(1, squash), pull.dy * math.max(1, squash)) *
          (9 * dt);
      _speed[i] *= math.max(0, 1 - 6 * dt);
      _at[i] += _speed[i] * dt;
    }
    for (var pass = 0; pass < 3; pass++) {
      for (var i = 0; i < _at.length; i++) {
        for (var j = i + 1; j < _at.length; j++) {
          final d = _at[j] - _at[i];
          final near = _size[i] + _size[j] + widget.gap;
          final far = d.distance;
          if (far >= near) continue;
          final way = far < 0.01 ? const Offset(1, 0) : d / far;
          final push = way * ((near - far) * 0.5);
          _at[i] -= push;
          _at[j] += push;
          // Shoved bubbles keep some of the push.
          _speed[i] -= push * (1.6 * dt * 60);
          _speed[j] += push * (1.6 * dt * 60);
        }
        final r = math.min(_size[i], _field.shortestSide / 2);
        _at[i] = Offset(
          _at[i].dx.clamp(r, math.max(r, _field.width - r)),
          _at[i].dy.clamp(r, math.max(r, _field.height - r)),
        );
      }
    }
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
    final idle = widget.idleColor ?? scheme.surface;
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, box) {
          _place(Size(box.maxWidth, widget.height));
          final faces = [
            for (final (i, topic) in widget.topics.indexed)
              _Bubble(
                topic: topic,
                chosen: widget.selected.contains(i),
                idle: idle,
                ink: scheme.onSurface,
                style: widget.textStyle,
                onTap: () => widget.onToggle(i),
              ),
          ];
          return AnimatedBuilder(
            animation: _frame,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, face) in faces.indexed)
                  Positioned.fromRect(
                    rect: Rect.fromCircle(
                      center: _at[i],
                      radius: math.max(4, _size[i]),
                    ),
                    child: face,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.topic,
    required this.chosen,
    required this.idle,
    required this.ink,
    required this.style,
    required this.onTap,
  });

  final Topic topic;
  final bool chosen;
  final Color idle;
  final Color ink;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on =
        ThemeData.estimateBrightnessForColor(topic.color) == Brightness.dark
        ? Colors.white
        : const Color(0xFF17191F);
    return Semantics(
      button: true,
      selected: chosen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: chosen ? 1 : 0),
          duration: Motion.duration(context, const Duration(milliseconds: 320)),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => CustomPaint(
            painter: _FillPainter(t, idle, topic.color),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    topic.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: Color.lerp(ink, on, t),
                    ).merge(style),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  _FillPainter(this.t, this.idle, this.color);
  final double t;
  final Color idle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    if (t < 1) canvas.drawCircle(c, r, Paint()..color = idle);
    if (t > 0) canvas.drawCircle(c, r * t, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.t != t || old.idle != idle || old.color != color;
}
