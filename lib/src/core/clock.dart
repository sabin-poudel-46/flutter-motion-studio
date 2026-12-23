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

  /// Whether the scene is standing still, because motion is reduced or because
  /// it has been removed. A finger that was down then goes on reporting.
  bool get still => !mounted || Motion.reduced(context);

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
    if (!mounted) return;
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

/// A [SceneClock] for pieces with a beginning, a middle and an end.
///
/// [time] counts from the first moment. After [length] seconds the piece has
/// arrived: it calls [arrived] and stops, or lives on if it [lingers].
mixin StoryClock<T extends StatefulWidget> on SceneClock<T> {
  bool _over = false;

  /// Seconds from the beginning to the end.
  double get length;

  /// Whether something keeps moving after the end.
  bool get lingers => false;

  /// Called once when the end is reached.
  void arrived() {}

  /// Whether the end has been reached.
  bool get over => _over;

  @override
  bool get awake => !_over || lingers;

  @override
  void advance(double dt) => _check();

  void _check() {
    if (_over || time < length) return;
    _over = true;
    arrived();
  }

  @override
  void settle() {
    time = length;
    if (_over) return;
    _over = true;
    // Reached in the middle of a build, so it is reported after it.
    Motion.report(arrived);
  }

  /// Plays from the beginning.
  void restart() {
    time = 0;
    _over = false;
    wake();
  }

  /// Progress of the part from [from] to [to] seconds, from 0 to 1.
  double part(double from, double to, [Curve curve = Curves.linear]) =>
      curve.transform(((time - from) / (to - from)).clamp(0.0, 1.0));
}
