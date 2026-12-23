import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// A draggable chain in which each bubble springs after the one ahead of it.
///
/// Let go and the leader docks to the nearest side with the others stacked
/// behind it.
class SpringTrail extends StatefulWidget {
  /// Creates a spring trail.
  const SpringTrail({
    super.key,
    required this.bubbles,
    this.bubbleSize = 64,
    this.stiffness = 320,
    this.damping = 21,
    this.restSpacing = const Offset(0, 7),
    this.margin = 14,
    this.initialAlignment = const Alignment(0.9, -0.2),
    this.onTap,
    this.child,
  });

  /// Bubbles, leader first.
  final List<Widget> bubbles;

  /// Bubble diameter.
  final double bubbleSize;

  /// Stiffness of the links.
  final double stiffness;

  /// Damping of the links. Lower values wobble for longer.
  final double damping;

  /// Offset between bubbles once docked.
  final Offset restSpacing;

  /// Distance from the edges once docked.
  final double margin;

  /// Starting position.
  final Alignment initialAlignment;

  /// Called when the leader is tapped.
  final VoidCallback? onTap;

  /// Content underneath.
  final Widget? child;

  @override
  State<SpringTrail> createState() => _SpringTrailState();
}

class _SpringTrailState extends State<SpringTrail>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  final ValueNotifier<int> _frame = ValueNotifier(0);
  List<Offset> _at = [];
  List<Offset> _speed = [];
  Offset _target = Offset.zero;
  Size _size = Size.zero;
  Duration _last = Duration.zero;
  bool _dragging = false;

  void _layout(Size size) {
    if (size == _size && _at.length == widget.bubbles.length) return;
    _size = size;
    _target = _dock(widget.initialAlignment.alongSize(size));
    _at = [
      for (var i = 0; i < widget.bubbles.length; i++)
        _targetOf(i, docked: true),
    ];
    _speed = List.filled(widget.bubbles.length, Offset.zero, growable: true);
  }

  Offset _dock(Offset p) {
    final r = widget.bubbleSize / 2 + widget.margin;
    return Offset(
      p.dx < _size.width / 2 ? r : _size.width - r,
      p.dy.clamp(r, math.max(r, _size.height - r)),
    );
  }

  Offset _targetOf(int i, {required bool docked}) {
    if (i == 0) return _target;
    return docked ? _target + widget.restSpacing * i.toDouble() : _at[i - 1];
  }

  void _wake() {
    if (Motion.reduced(context)) {
      for (var i = 0; i < _at.length; i++) {
        _at[i] = _targetOf(i, docked: !_dragging);
      }
      _frame.value++;
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = elapsed;
    var energy = 0.0;
    // Two half-steps keep stiff links stable at 60 Hz.
    for (var k = 0; k < 2; k++) {
      final h = dt / 2;
      for (var i = 0; i < _at.length; i++) {
        if (i == 0 && _dragging) {
          _at[0] = _target;
          continue;
        }
        final pull = _targetOf(i, docked: !_dragging) - _at[i];
        // Followers are looser than the leader, so the chain fans out.
        final k = widget.stiffness / (1 + i * 0.22);
        _speed[i] += (pull * k - _speed[i] * widget.damping) * h;
        _at[i] += _speed[i] * h;
        energy = math.max(energy, pull.distance + _speed[i].distance * 0.05);
      }
    }
    _frame.value++;
    if (!_dragging && energy < 0.05) _ticker.stop();
  }

  void _end(DragEndDetails d) {
    _dragging = false;
    final v = d.velocity.pixelsPerSecond;
    _speed[0] = v;
    // Dock where the throw was heading, not where the finger left off.
    _target = _dock(_at[0] + v * 0.12);
    _wake();
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _layout(box.biggest);
      return Stack(
        fit: StackFit.expand,
        children: [
          ?widget.child,
          ValueListenableBuilder(
            valueListenable: _frame,
            builder: (context, _, _) => Stack(
              children: [
                for (var i = widget.bubbles.length - 1; i >= 0; i--)
                  Positioned(
                    left: _at[i].dx - widget.bubbleSize / 2,
                    top: _at[i].dy - widget.bubbleSize / 2,
                    width: widget.bubbleSize,
                    height: widget.bubbleSize,
                    child: i == 0 ? _leader() : _follower(i),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _follower(int i) => IgnorePointer(
    child: ExcludeSemantics(
      child: Transform.scale(
        scale: 1 - i * 0.05,
        child: ClipOval(child: widget.bubbles[i]),
      ),
    ),
  );

  Widget _leader() => GestureDetector(
    onTap: widget.onTap,
    onPanStart: (_) {
      _dragging = true;
      _target = _at[0];
      _wake();
    },
    onPanUpdate: (d) {
      _target += d.delta;
      _wake();
    },
    onPanEnd: _end,
    onPanCancel: () {
      if (!_dragging) return;
      _dragging = false;
      _target = _dock(_at[0]);
      _wake();
    },
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipOval(child: widget.bubbles[0]),
    ),
  );
}
