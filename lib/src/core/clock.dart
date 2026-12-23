import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Frame clock for simulations and continuous scenes.
///
/// Mix it into a [State], paint from [frame], and move things in [advance]. The
/// ticker sleeps whenever [awake] is false and never runs under reduced motion,
/// when [settle] is called instead.
mixin SceneClock<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  /// Notifies once per frame. Give it to `CustomPainter(repaint:)`.
  final ValueNotifier<int> frame = ValueNotifier(0);

  /// Scene seconds since the start, scaled by [pace].
  double time = 0;

  Ticker? _ticker;
  Duration _last = Duration.zero;

  /// Playback rate of the scene.
  double get pace => 1;

  /// Whether the scene still has something to do.
  bool get awake => true;

  /// Whether the scene is standing still because motion is reduced.
  bool get still => Motion.reduced(context);

  /// Moves the scene on by [dt] seconds, already scaled and capped.
  void advance(double dt);

  /// Puts the scene in a finished, presentable state without moving.
  void settle() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    wake();
  }

  /// Starts the clock if there is work to do. Call it after any change.
  void wake() {
    if (still) {
      _ticker?.stop();
      settle();
      // Listeners may be building, so they hear about it once that is over.
      Motion.report(() {
        if (mounted) frame.value++;
      });
      return;
    }
    final ticker = _ticker ??= createTicker(_tick);
    if (awake && !ticker.isActive) {
      _last = Duration.zero;
      ticker.start();
    }
  }

  void _tick(Duration now) {
    // Capped so that a dropped frame slows the scene instead of tearing it.
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20) * pace;
    _last = now;
    time += dt;
    advance(dt);
    frame.value++;
    if (!awake) _ticker?.stop();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    frame.dispose();
    super.dispose();
  }
}
