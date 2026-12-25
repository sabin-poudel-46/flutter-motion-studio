// Pictures of a few painted components in the middle of their motion.
//
//   flutter test --update-goldens test/golden_test.dart
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lets edges differ a little, since they do between systems.
class _Tolerant extends LocalFileComparator {
  _Tolerant(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    final passed = result.passed || result.diffPercent <= 0.02;
    if (!passed) {
      throw FlutterError(await generateFailureOutput(result, golden, basedir));
    }
    result.dispose();
    return passed;
  }
}

void main() {
  final standard = goldenFileComparator;
  setUpAll(() {
    final base = (standard as LocalFileComparator).basedir;
    goldenFileComparator = _Tolerant(
      File.fromUri(base.resolve('golden_test.dart')).uri,
    );
  });
  tearDownAll(() => goldenFileComparator = standard);

  /// Mounts [build] off, turns it on, and takes a picture at each of [at].
  void picture(
    String name,
    Widget Function(bool on) build, {
    List<int> at = const [240, 1600],
    Size size = const Size(240, 240),
  }) => testWidgets(name, (tester) async {
    final key = GlobalKey();
    Widget host({required bool on}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: Colors.white,
              child: SizedBox.fromSize(
                size: size,
                child: Center(child: build(on)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host(on: false));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpWidget(host(on: true));
    var now = 0;
    for (final ms in at) {
      for (; now < ms; now += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('goldens/${name}_$ms.png'),
      );
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  picture(
    'like_button',
    (on) => LikeButton(liked: on, onChanged: (_) {}, size: 110),
  );
  picture(
    'day_night_toggle',
    (on) => DayNightToggle(isNight: on, onChanged: (_) {}),
  );
  picture('ink_checkbox', (on) => InkCheckbox(value: on, onChanged: (_) {}));
  picture('progress_ring', (on) => ProgressRing(value: on ? 0.8 : 0.1));
  picture('wave_progress', (on) => WaveProgress(value: on ? 0.8 : 0.2));
  picture('gooey_loader', (_) => const GooeyLoader(size: 160));
  picture(
    'heat_grid',
    (_) => HeatGrid(values: [for (var i = 0; i < 56; i++) (i * 7 % 11) / 10]),
    at: const [1600],
  );
  picture(
    'radar_morph',
    (on) => RadarMorph(
      values: on ? const [0.9, 0.3, 0.7, 0.5] : const [0.2, 0.8, 0.4, 0.9],
      axes: const ['', '', '', ''],
    ),
  );
}
