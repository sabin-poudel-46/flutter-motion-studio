import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/motion.dart';

/// Text that arrives in pieces and settles in word by word.
///
/// Network chunks are uneven. New words queue up and are let in at a steady
/// pace that quickens when the queue grows, so it reads calmly and still keeps
/// up.
class StreamingText extends StatefulWidget {
  /// Creates a streaming text.
  const StreamingText({
    super.key,
    required this.text,
    this.streaming = true,
    this.style,
    this.wordsPerSecond = 16,
    this.fade = const Duration(milliseconds: 420),
    this.dotColor,
    this.onSettled,
  }) : assert(wordsPerSecond > 0);

  /// Everything received so far. Grow it as chunks arrive.
  final String text;

  /// Whether more is coming. Shows a pulsing dot at the end.
  final bool streaming;

  /// Text style.
  final TextStyle? style;

  /// Normal pace of new words.
  final double wordsPerSecond;

  /// Time for a word to come fully into view.
  final Duration fade;

  /// Colour of the dot. Defaults to primary.
  final Color? dotColor;

  /// Called when the last word is in view and [streaming] is false.
  final VoidCallback? onSettled;

  @override
  State<StreamingText> createState() => _StreamingTextState();
}

class _StreamingTextState extends State<StreamingText>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  List<String> _words = [];
  // Moment each word was let in, in seconds.
  final List<double> _born = [];
  double _now = 0;
  double _credit = 1;
  Duration _last = Duration.zero;
  bool _told = false;

  static List<String> _split(String s) => [
    for (final m in RegExp(r'\s*\S+|\s+$').allMatches(s)) m[0]!,
  ];

  @override
  void initState() {
    super.initState();
    _words = _split(widget.text);
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StreamingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.text.startsWith(oldWidget.text)) {
      // Replaced rather than continued: begin again.
      _born.clear();
      _credit = 1;
    }
    if (oldWidget.text != widget.text ||
        oldWidget.streaming != widget.streaming) {
      _words = _split(widget.text);
      if (_born.length > _words.length) _born.length = _words.length;
      _told = false;
    }
    _sync();
  }

  double get _fade => math.max(0.001, widget.fade.inMicroseconds / 1e6);

  bool get _busy =>
      widget.streaming ||
      _born.length < _words.length ||
      (_born.isNotEmpty && _now - _born.last < _fade);

  void _sync() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      while (_born.length < _words.length) {
        _born.add(_now - _fade);
      }
      _tell();
    } else if (_busy && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tell() {
    if (_told || widget.streaming) return;
    _told = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSettled?.call();
    });
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    setState(() {
      _now += dt;
      final waiting = _words.length - _born.length;
      if (waiting > 0) {
        // Up to four times as fast when far behind.
        final rush = 1 + math.min(3.0, waiting / 14);
        _credit += dt * widget.wordsPerSecond * rush;
        while (_credit >= 1 && _born.length < _words.length) {
          _born.add(_now);
          _credit -= 1;
        }
      } else {
        _credit = math.min(1, _credit + dt * widget.wordsPerSecond);
      }
    });
    if (!_busy) {
      _ticker.stop();
      _tell();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final ink = style.color ?? scheme.onSurface;
    // Settled words are one span; only the newest few are styled one by one.
    var settled = 0;
    while (settled < _born.length && _now - _born[settled] >= _fade) {
      settled++;
    }
    final dot = widget.streaming && !Motion.reduced(context);
    final pulse = 0.5 + 0.5 * math.sin(_now * 6);
    final size = (style.fontSize ?? 14) * 0.62;
    return Semantics(
      label: widget.text,
      liveRegion: !widget.streaming,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: _words.take(settled).join()),
            for (var i = settled; i < _born.length; i++)
              TextSpan(
                text: _words[i],
                style: TextStyle(
                  color: ink.withValues(
                    alpha:
                        ink.a *
                        Curves.easeOut.transform(
                          ((_now - _born[i]) / _fade).clamp(0.0, 1.0),
                        ),
                  ),
                ),
              ),
            if (dot)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Transform.scale(
                    scale: 0.72 + 0.28 * pulse,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.dotColor ?? scheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
