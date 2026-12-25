// Measures frame times of the heavier pieces in a real window.
//
//   flutter run --profile -d macos -t tool/profile.dart
//   (add --dart-define=ONLY=deep-field,genesis for some of them)
//
// Every piece fills the window and plays its own demo while the engine reports
// how long each frame took to build and to rasterise. Results are printed as a
// Markdown table; a debug build says so, as its numbers mean nothing.
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motion_studio_showcase/app/theme.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/widgets/live_stage.dart';

const _only = String.fromEnvironment('ONLY');
const _pieces = [
  'flow-lines',
  'living-contours',
  'water-ripple',
  'ink-water',
  'liquid-metal', //
  'particle-figure', 'disintegrate', 'murmuration', 'fireflies',
  'northern-lights', 'silk-gradient', 'light-shafts', 'dot-globe',
  'knot-ribbon', 'block-field', 'plasma-globe', 'holo-foil', 'light-painting',
  'elastic-picture', 'burn-through', 'tile-turn', 'crt-screen',
  'halftone-picture', 'kaleidoscope', 'glitch-burst', 'daybreak', 'genesis',
  'title-sequence', 'planet-dance', 'deep-field', 'tide-change',
];

void main() => runApp(const _Profiler());

class _Profiler extends StatefulWidget {
  const _Profiler();

  @override
  State<_Profiler> createState() => _ProfilerState();
}

class _ProfilerState extends State<_Profiler> {
  final List<FrameTiming> _frames = [];
  final LiveStageController _stage = LiveStageController();
  MotionEntry? _entry;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_frames.addAll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  Future<void> _measure() async {
    final view = View.of(context);
    final size = view.physicalSize / view.devicePixelRatio;
    final rate = view.display.refreshRate;
    void say(String line) => stdout.writeln('PROFILE $line');
    say(
      '${kProfileMode ? 'profile' : 'NOT PROFILE'} mode, '
      '${Platform.operatingSystem}, ${size.width.round()}×'
      '${size.height.round()} at ${view.devicePixelRatio}×, '
      '${rate.round()} Hz display',
    );
    say(
      '| Piece | Frames/s | Build p50 | p90 | p99 | Raster p50 | p90 | p99 | Over 16.7 ms | Memory |',
    );
    say('| --- | --: | --: | --: | --: | --: | --: | --: | --: | --: |');
    final wanted = _only.isEmpty ? _pieces : _only.split(',');
    // Shaders and fonts settle first, so that nobody pays for the others.
    await _play(wanted.first, const Duration(seconds: 3));
    for (final id in wanted) {
      await _play(id, const Duration(milliseconds: 600));
      _frames.clear();
      final watch = Stopwatch()..start();
      await _play(id, const Duration(seconds: 7), keep: true);
      // Timings arrive in batches of up to a second.
      final seconds = watch.elapsedMilliseconds / 1000;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final n = _frames.length;
      if (n == 0) continue;
      String at(List<int> us, double q) =>
          (us[((us.length - 1) * q).round()] / 1000).toStringAsFixed(1);
      final build = [for (final f in _frames) f.buildDuration.inMicroseconds]
        ..sort();
      final raster = [for (final f in _frames) f.rasterDuration.inMicroseconds]
        ..sort();
      final late = _frames
          .where(
            (f) =>
                f.buildDuration.inMicroseconds > 16667 ||
                f.rasterDuration.inMicroseconds > 16667,
          )
          .length;
      say(
        '| $id | ${(n / (seconds + 1.1)).toStringAsFixed(0)} '
        '| ${at(build, 0.5)} | ${at(build, 0.9)} | ${at(build, 0.99)} '
        '| ${at(raster, 0.5)} | ${at(raster, 0.9)} | ${at(raster, 0.99)} '
        '| $late of $n | ${ProcessInfo.currentRss ~/ (1 << 20)} MB |',
      );
    }
    say('done');
    exit(0);
  }

  Future<void> _play(String id, Duration length, {bool keep = false}) async {
    final entry = catalog.firstWhere((e) => e.id == id);
    if (!keep || _entry != entry) setState(() => _entry = entry);
    if (keep) _stage.replay();
    await Future<void>.delayed(length);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: showcaseTheme(Brightness.light),
    home: Material(
      child: LayoutBuilder(
        builder: (context, box) => _entry == null
            ? const SizedBox()
            : LiveStage(
                key: ValueKey(_entry!.id),
                entry: _entry!,
                knobs: KnobValues(_entry!.knobs),
                controller: _stage,
                radius: 0,
                size: box.biggest,
              ),
      ),
    ),
  );
}
