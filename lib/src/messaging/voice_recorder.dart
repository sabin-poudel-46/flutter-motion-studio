import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

enum _Mode { idle, holding, locked }

/// Hold-to-record control with a live waveform.
///
/// Hold to record and let go to send. Slide left to cancel, or up to lock and
/// keep talking hands-free. Recording itself is up to you; this reports when it
/// should start and how it ended.
class VoiceRecorder extends StatefulWidget {
  /// Creates a voice recorder bar.
  const VoiceRecorder({
    super.key,
    required this.child,
    required this.onSend,
    this.onStart,
    this.onCancel,
    this.level,
    this.color,
    this.backgroundColor,
    this.recordColor = const Color(0xFFE5383B),
    this.height = 56,
    this.cancelDistance = 110,
    this.lockDistance = 76,
    this.holdDelay = const Duration(milliseconds: 160),
    this.cancelLabel = 'Slide to cancel',
    this.semanticLabel = 'Record a voice message',
  });

  /// Shown while idle, usually the text field.
  final Widget child;

  /// Called with the length of a finished recording.
  final ValueChanged<Duration> onSend;

  /// Called when recording should begin.
  final VoidCallback? onStart;

  /// Called when a recording is thrown away.
  final VoidCallback? onCancel;

  /// Reads the current microphone level from 0 to 1. Polled while recording.
  final double Function()? level;

  /// Button and waveform colour. Defaults to primary.
  final Color? color;

  /// Bar colour. Defaults to surface.
  final Color? backgroundColor;

  /// Recording light.
  final Color recordColor;

  /// Bar height.
  final double height;

  /// How far left to slide to cancel.
  final double cancelDistance;

  /// How far up to slide to lock.
  final double lockDistance;

  /// How long to hold before recording starts.
  final Duration holdDelay;

  /// Hint shown while holding.
  final String cancelLabel;

  /// Accessibility label of the button.
  final String semanticLabel;

  @override
  State<VoiceRecorder> createState() => _VoiceRecorderState();
}

class _VoiceRecorderState extends State<VoiceRecorder>
    with SingleTickerProviderStateMixin {
  static const _sampleEvery = 0.07;

  late final Ticker _ticker;
  final ValueNotifier<double> _elapsed = ValueNotifier(0);
  final List<double> _samples = [];
  _Mode _mode = _Mode.idle;
  Offset _pull = Offset.zero;
  double _smooth = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  void _tick(Duration now) {
    final t = now.inMicroseconds / 1e6;
    final level = (widget.level?.call() ?? 0.5).clamp(0.0, 1.0);
    _smooth += (level - _smooth) * 0.35;
    while (_samples.length * _sampleEvery < t) {
      _samples.add(_smooth);
    }
    _elapsed.value = t;
  }

  void _start(_Mode mode) {
    if (_mode != _Mode.idle) return;
    _samples.clear();
    _elapsed.value = 0;
    _smooth = 0;
    _ticker.start();
    setState(() {
      _mode = mode;
      _pull = Offset.zero;
    });
    widget.onStart?.call();
  }

  void _stop({required bool send}) {
    if (_mode == _Mode.idle) return;
    final length = Duration(microseconds: (_elapsed.value * 1e6).round());
    _ticker.stop();
    setState(() {
      _mode = _Mode.idle;
      _pull = Offset.zero;
    });
    if (send) {
      widget.onSend(length);
    } else {
      widget.onCancel?.call();
    }
  }

  void _move(LongPressMoveUpdateDetails d) {
    if (_mode != _Mode.holding) return;
    final o = d.localOffsetFromOrigin;
    if (o.dx < -widget.cancelDistance) return _stop(send: false);
    if (o.dy < -widget.lockDistance) {
      setState(() {
        _mode = _Mode.locked;
        _pull = Offset.zero;
      });
      return;
    }
    // Follows one axis at a time, whichever the finger has chosen.
    setState(
      () => _pull = o.dx.abs() > o.dy.abs()
          ? Offset(math.min(0, o.dx), 0)
          : Offset(0, math.min(0, o.dy)),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  static String _clock(double seconds) {
    final s = seconds.floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    final recording = _mode != _Mode.idle;
    final locked = _mode == _Mode.locked;
    final h = widget.height;
    final cancel = (-_pull.dx / widget.cancelDistance).clamp(0.0, 1.0);
    final lock = (-_pull.dy / widget.lockDistance).clamp(0.0, 1.0);
    return SizedBox(
      height: h,
      child: SpringBuilder(
        value: recording ? 1 : 0,
        spring: MotionSprings.smooth,
        builder: (context, on, _) {
          final t = on.clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                right: h + 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.backgroundColor ?? scheme.surface,
                    borderRadius: BorderRadius.circular(h / 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(h / 2),
                    child: Stack(
                      children: [
                        if (t < 1)
                          Positioned.fill(
                            child: IgnorePointer(
                              ignoring: recording,
                              child: Opacity(
                                opacity: 1 - t,
                                child: Transform.translate(
                                  offset: Offset(-24 * t, 0),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: widget.child,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (t > 0)
                          Positioned.fill(
                            child: Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(30 * (1 - t), 0),
                                child: _strip(scheme, color, cancel, locked),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_mode == _Mode.holding)
                Positioned(
                  right: h / 2 - 20,
                  bottom: h + 16 + 6 * t,
                  child: Opacity(
                    opacity: t,
                    child: _LockHint(lock, scheme.surface, color),
                  ),
                ),
              Positioned(
                // Keeps its recognisers when the lock hint comes and goes.
                key: const ValueKey('button'),
                right: 0,
                top: 0,
                child: _button(scheme, color, t, recording, locked),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _strip(ColorScheme scheme, Color color, double cancel, bool locked) =>
      Row(
        children: [
          const SizedBox(width: 6),
          if (locked)
            IconButton(
              tooltip: 'Delete recording',
              onPressed: () => _stop(send: false),
              icon: const Icon(Icons.delete_outline_rounded),
            )
          else
            SizedBox(
              width: 34,
              child: ValueListenableBuilder(
                valueListenable: _elapsed,
                builder: (context, t, _) => Icon(
                  Icons.circle,
                  size: 12,
                  color: widget.recordColor.withValues(
                    alpha: 0.55 + 0.45 * math.cos(t * math.pi * 2),
                  ),
                ),
              ),
            ),
          ValueListenableBuilder(
            valueListenable: _elapsed,
            builder: (context, t, _) => Text(
              _clock(t),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 1 - cancel * 0.8,
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size.fromHeight(widget.height * 0.56),
                    painter: _WavePainter(
                      _elapsed,
                      _samples,
                      color,
                      _sampleEvery,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (!locked)
            Flexible(
              flex: 3,
              child: Transform.translate(
                offset: Offset(-26 * cancel, 0),
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      Flexible(
                        child: Text(
                          widget.cancelLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            color: Color.lerp(
                              scheme.onSurfaceVariant,
                              widget.recordColor,
                              cancel,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SizedBox(width: locked ? 14 : 8),
        ],
      );

  Widget _button(
    ColorScheme scheme,
    Color color,
    double t,
    bool recording,
    bool locked,
  ) {
    final h = widget.height;
    return Semantics(
      button: true,
      label: recording ? 'Send voice message' : widget.semanticLabel,
      excludeSemantics: true,
      // Holding is hard with a screen reader, so a tap records hands-free.
      onTap: () => recording ? _stop(send: true) : _start(_Mode.locked),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          if (locked)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (r) => r.onTap = () => _stop(send: true),
                ),
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(duration: widget.holdDelay),
                (r) => r
                  ..onLongPressStart = ((_) => _start(_Mode.holding))
                  ..onLongPressMoveUpdate = _move
                  ..onLongPressEnd = ((_) {
                    if (_mode == _Mode.holding) _stop(send: true);
                  })
                  ..onLongPressCancel = () {
                    if (_mode == _Mode.holding) _stop(send: false);
                  },
              ),
        },
        child: SpringOffsetBuilder(
          value: _pull,
          child: SizedBox.square(
            dimension: h,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: Motion.duration(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: Icon(
                    locked ? Icons.arrow_upward_rounded : Icons.mic_rounded,
                    key: ValueKey(locked),
                    color: scheme.onPrimary,
                  ),
                ),
              ],
            ),
          ),
          builder: (context, pull, child) => Transform.translate(
            offset: pull,
            child: ValueListenableBuilder(
              valueListenable: _elapsed,
              child: child,
              builder: (context, _, child) => Transform.scale(
                // Grows when held, and a little more with your voice.
                scale: locked ? 1 : 1 + 0.22 * t + 0.16 * _smooth * t,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LockHint extends StatelessWidget {
  const _LockHint(this.progress, this.color, this.active);
  final double progress;
  final Color color;
  final Color active;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: Offset(0, 10 * progress),
    child: Container(
      width: 40,
      height: 62 - 18 * progress,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(
        progress > 0.7 ? Icons.lock_rounded : Icons.lock_open_rounded,
        size: 19,
        color: Color.lerp(
          Theme.of(context).colorScheme.onSurfaceVariant,
          active,
          progress,
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.elapsed, this.samples, this.color, this.every)
    : super(repaint: elapsed);

  final ValueNotifier<double> elapsed;
  final List<double> samples;
  final Color color;
  final double every;

  @override
  void paint(Canvas canvas, Size size) {
    const pitch = 5.0;
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    // Slides continuously rather than jumping one bar per sample.
    final shift = (elapsed.value / every - samples.length + 1) * pitch;
    for (var i = samples.length - 1; i >= 0; i--) {
      final x = size.width - 2 - shift - (samples.length - 1 - i) * pitch;
      if (x < 2) break;
      if (x > size.width - 1) continue;
      final age = (samples.length - i) * every;
      final grow = Curves.easeOut.transform(math.min(1, age / 0.16));
      final half = math.max(1.2, (size.height / 2 - 2) * samples[i] * grow);
      final fade = math.min(1.0, x / 26);
      final y = size.height / 2;
      canvas.drawLine(
        Offset(x, y - half),
        Offset(x, y + half),
        paint..color = color.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.color != color || old.samples != samples;
}
