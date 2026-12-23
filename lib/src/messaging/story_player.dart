import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Timed stories with segmented progress.
///
/// Tap the right side to skip and the left to go back. Hold to pause; the
/// interface steps out of the way until you let go.
class StoryPlayer extends StatefulWidget {
  /// Creates a story player.
  const StoryPlayer({
    super.key,
    required this.count,
    required this.builder,
    this.storyDuration = const Duration(seconds: 5),
    this.onFinished,
    this.onChanged,
    this.header,
    this.barHeight = 3.5,
    this.barColor = Colors.white,
    this.autoplay = true,
    this.transitionDuration = const Duration(milliseconds: 320),
  }) : assert(count > 0);

  /// Number of stories.
  final int count;

  /// Builds a story.
  final IndexedWidgetBuilder builder;

  /// Time each story stays.
  final Duration storyDuration;

  /// Called after the last story.
  final VoidCallback? onFinished;

  /// Called when another story is shown.
  final ValueChanged<int>? onChanged;

  /// Shown under the progress bars, usually an avatar and name.
  final Widget? header;

  /// Thickness of the progress bars.
  final double barHeight;

  /// Colour of the progress bars.
  final Color barColor;

  /// Whether stories advance by themselves. Off under reduced motion.
  final bool autoplay;

  /// Time for one story to give way to the next.
  final Duration transitionDuration;

  @override
  State<StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends State<StoryPlayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(vsync: this, duration: widget.storyDuration)
        ..addStatusListener((s) {
          if (s.isCompleted) _go(1);
        });
  int _index = 0;
  bool _held = false;
  bool _done = false;
  bool _started = false;
  double _downX = 0;

  void _run() {
    if (widget.autoplay && !Motion.reduced(context)) {
      _time.forward();
    }
  }

  void _go(int by) {
    final next = _index + by;
    if (next >= widget.count) {
      if (_done) return;
      _done = true;
      _time.value = 1;
      widget.onFinished?.call();
      return;
    }
    _done = false;
    _time.value = 0;
    if (next >= 0) {
      setState(() => _index = next);
      widget.onChanged?.call(next);
    }
    _run();
  }

  void _hold(bool held) {
    if (_held == held) return;
    setState(() => _held = held);
    if (held) {
      _time.stop();
    } else if (!_done) {
      _run();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run();
  }

  @override
  void didUpdateWidget(StoryPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _time.duration = widget.storyDuration;
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Story ${_index + 1} of ${widget.count}',
    onIncrease: () => _go(1),
    onDecrease: () => _go(-1),
    increasedValue: 'Next story',
    decreasedValue: 'Previous story',
    value: '${_index + 1}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (d) => _downX = d.localPosition.dx,
      onTap: () {
        final width = context.size?.width ?? 0;
        _go(_downX < width * 0.32 ? -1 : 1);
      },
      onLongPressStart: (_) => _hold(true),
      onLongPressEnd: (_) => _hold(false),
      onLongPressCancel: () => _hold(false),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: Motion.duration(context, widget.transitionDuration),
            switchInCurve: MotionCurves.enter,
            switchOutCurve: Curves.easeIn,
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween<double>(begin: 1.08, end: 1).animate(a),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(_index),
              child: widget.builder(context, _index),
            ),
          ),
          AnimatedOpacity(
            duration: Motion.duration(
              context,
              const Duration(milliseconds: 200),
            ),
            opacity: _held ? 0 : 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size.fromHeight(widget.barHeight),
                      painter: _BarsPainter(
                        _time,
                        _index,
                        widget.count,
                        widget.barColor,
                      ),
                    ),
                  ),
                  if (widget.header != null) ...[
                    const SizedBox(height: 12),
                    widget.header!,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.time, this.index, this.count, this.color)
    : super(repaint: time);

  final Animation<double> time;
  final int index;
  final int count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 5.0;
    final w = math.max(1.0, (size.width - gap * (count - 1)) / count);
    final r = Radius.circular(size.height / 2);
    for (var i = 0; i < count; i++) {
      final box = Rect.fromLTWH(i * (w + gap), 0, w, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, r),
        Paint()..color = color.withValues(alpha: 0.36),
      );
      final fill = i < index
          ? 1.0
          : i == index
          ? time.value
          : 0.0;
      if (fill <= 0) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            box.left,
            0,
            math.max(size.height, w * fill),
            size.height,
          ),
          r,
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.index != index || old.count != count || old.color != color;
}
