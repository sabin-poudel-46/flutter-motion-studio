import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motion_studio_showcase/app/theme.dart';
import 'package:motion_studio_showcase/catalog/entry.dart';
import 'package:motion_studio_showcase/catalog/motion_script.dart';
import 'package:motion_studio_showcase/widgets/motion_stage.dart';

/// Loads the real fonts, which `flutter test` replaces with boxes by default.
Future<void> loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final item in manifest.cast<Map<String, dynamic>>()) {
    final family = item['family'] as String;
    final loader = FontLoader(family);
    for (final font in (item['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Fonts, and shaders, which cannot finish loading on the test clock.
Future<void> prepare() async {
  await loadFonts();
  await MotionShaders.precache([
    for (final file in Directory('../shaders').listSync())
      file.uri.pathSegments.last.split('.').first,
  ]);
}

/// A [MotionScript] on the test clock. Every 20 ms of animation time is one
/// pumped frame.
class PumpedScript extends MotionScript {
  PumpedScript(this.tester, this.canvasKey, {this.onFrame});

  final WidgetTester tester;
  final GlobalKey canvasKey;
  final Future<void> Function()? onFrame;

  static const frame = Duration(milliseconds: 20);

  @override
  BuildContext get stage => canvasKey.currentContext!;

  @override
  Future<void> wait(int ms) async {
    for (var t = 0; t < ms; t += frame.inMilliseconds) {
      await tester.pump(frame);
      await onFrame?.call();
    }
  }
}

/// The preview stage in a minimal app, as the preview screen hosts it.
class StageHost extends StatelessWidget {
  const StageHost({
    super.key,
    required this.entry,
    required this.canvasKey,
    this.boundaryKey,
    this.script,
    this.knobs,
    this.brightness = Brightness.light,
    this.size = stageSize,
    this.reduceMotion = false,
    this.paused = false,
    this.speed = 1,
    this.direction = TextDirection.ltr,
  });

  final MotionEntry entry;
  final GlobalKey canvasKey;
  final GlobalKey? boundaryKey;
  final MotionScript? script;
  final KnobValues? knobs;
  final Brightness brightness;
  final Size size;
  final bool reduceMotion;
  final bool paused;
  final double speed;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: showcaseTheme(brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Directionality(textDirection: direction, child: child!),
    ),
    home: Center(
      child: SizedBox.fromSize(
        size: size,
        child: RepaintBoundary(
          key: boundaryKey,
          child: MotionScope(
            paused: paused,
            speed: speed,
            child: MotionStage(
              entry: entry,
              knobs: knobs ?? KnobValues(entry.knobs),
              touch: script?.touch,
              canvasKey: canvasKey,
              radius: 0,
            ),
          ),
        ),
      ),
    ),
  );
}

String env(String name, [String fallback = '']) =>
    Platform.environment[name] ?? fallback;
