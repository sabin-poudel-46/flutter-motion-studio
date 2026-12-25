// Runs every component in the catalog through the same set of requirements,
// using the gestures of its own demo.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart'
    show MotionShaders;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/catalog/properties.g.dart';

import '../tool/harness.dart';

/// Plays gestures several times faster than intended, so that each one lands
/// while the previous animation is still running.
class HurriedScript extends PumpedScript {
  HurriedScript(super.tester, super.canvasKey);

  @override
  Future<void> wait(int ms) => super.wait(ms > 100 ? ms ~/ 6 : ms);
}

Future<void> settle(WidgetTester tester, [int ms = 6000]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<int> fingerprint(WidgetTester tester, GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 0.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return Object.hashAll(bytes!.buffer.asUint8List());
  }))!;
}

/// Number of clearly different colours on the stage.
Future<int> tones(WidgetTester tester, GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 0.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final list = bytes!.buffer.asUint8List();
    return {
      for (var i = 0; i < list.length; i += 4)
        (list[i] >> 4, list[i + 1] >> 4, list[i + 2] >> 4),
    }.length;
  }))!;
}

void main() {
  setUpAll(prepare);

  /// Mounts [entry], runs [body], unmounts it and lets pending work finish.
  Future<void> stage(
    WidgetTester tester,
    MotionEntry entry,
    Future<void> Function(PumpedScript script, GlobalKey boundary) body, {
    Brightness brightness = Brightness.light,
    bool reduceMotion = false,
    double speed = 1,
    TextDirection direction = TextDirection.ltr,
    KnobValues? knobs,
    PumpedScript Function(WidgetTester, GlobalKey)? script,
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final canvas = GlobalKey();
    final boundary = GlobalKey();
    final run = script?.call(tester, canvas) ?? PumpedScript(tester, canvas);
    try {
      await tester.pumpWidget(
        StageHost(
          entry: entry,
          canvasKey: canvas,
          boundaryKey: boundary,
          script: run,
          knobs: knobs,
          brightness: brightness,
          reduceMotion: reduceMotion,
          speed: speed,
          direction: direction,
        ),
      );
      await body(run, boundary);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      debugDefaultTargetPlatformOverride = null;
    }
  }

  test('ids, names and files are unique and documented', () {
    expect({for (final e in catalog) e.id}, hasLength(catalog.length));
    expect({for (final e in catalog) e.name}, hasLength(catalog.length));
    for (final e in catalog) {
      expect(File('../${e.sourcePath}').existsSync(), isTrue, reason: e.id);
      expect(componentProperties[e.component], isNotEmpty, reason: e.id);
      final names = componentProperties[e.component]!.map((p) => p.name);
      expect(names.toSet(), hasLength(names.length), reason: e.id);
    }
  });

  test('every source file in the library has a catalog entry', () {
    final files = Directory('../lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path.substring(3))
        .where((p) => !p.contains('/core/'))
        .toSet();
    expect(files, {for (final e in catalog) e.sourcePath});
  });

  test('implicit and explicit labels match the source', () {
    final timeline = RegExp(
      r'AnimationController[ (.]|createTicker|extends \w*Route\b|'
      r'extends PageRouteBuilder|RawDialogRoute|PageController|ScrollController|'
      r'ScrollPosition|SliverPersistentHeaderDelegate|SceneClock|StoryClock|'
      r'extends ChangeoverState|TabController|Hero\(',
    );
    for (final e in catalog) {
      final source = File('../${e.sourcePath}').readAsStringSync();
      expect(
        timeline.hasMatch(source),
        e.technique == Technique.explicit,
        reason: '${e.component} is labelled ${e.technique.label}',
      );
    }
  });

  test('components depend on Flutter and the shared core only', () {
    for (final e in catalog) {
      final imports = RegExp("import '([^']+)'")
          .allMatches(File('../${e.sourcePath}').readAsStringSync())
          .map((m) => m[1]!);
      for (final i in imports) {
        expect(
          i.startsWith('dart:') ||
              i.startsWith('package:flutter/') ||
              i.startsWith('package:material_ui/') ||
              i.startsWith('../core/') ||
              // Compositions are made of other components.
              e.category == MotionCategory.compositions,
          isTrue,
          reason: '${e.sourcePath} imports $i',
        );
      }
    }
  });

  for (final entry in catalog) {
    group(entry.id, () {
      testWidgets('animates, then comes to rest', (tester) async {
        await stage(tester, entry, (script, boundary) async {
          final seen = <int>{await fingerprint(tester, boundary)};
          var frame = 0;
          final watched = PumpedScript(
            tester,
            script.canvasKey,
            onFrame: () async {
              if (frame++ % 6 == 0) {
                seen.add(await fingerprint(tester, boundary));
              }
            },
          );
          await entry.script(watched);
          // Initial state, final state and several distinct steps between.
          expect(seen.length, greaterThan(6));
          script.unfocus();
          await settle(tester);
          // The glass demo sits on a drifting background of its own.
          if (!entry.loops && entry.id != 'glass-panel') {
            expect(
              tester.binding.hasScheduledFrame,
              isFalse,
              reason: 'still asking for frames at rest',
            );
          }
        });
      });

      if (entry.loops) {
        testWidgets('keeps running while active', (tester) async {
          await stage(tester, entry, (_, boundary) async {
            await settle(tester, 4000);
            final before = await fingerprint(tester, boundary);
            await settle(tester, 350);
            expect(await fingerprint(tester, boundary), isNot(before));
          });
        });
      }

      if (componentFiles[entry.component]!.any((f) => f.endsWith('.frag'))) {
        testWidgets('without shader support', (tester) async {
          MotionShaders.enabled = false;
          addTearDown(() => MotionShaders.enabled = true);
          await stage(tester, entry, (script, boundary) async {
            await entry.script(script);
            await tester.pump();
            expect(
              await tones(tester, boundary),
              greaterThan(12),
              reason: 'the fallback should still be a picture',
            );
          });
        });
      }

      testWidgets('dark theme', (tester) async {
        await stage(
          tester,
          entry,
          (script, _) => entry.script(script),
          brightness: Brightness.dark,
        );
      });

      testWidgets('rapid, interrupted interaction', (tester) async {
        await stage(tester, entry, (script, _) async {
          for (var i = 0; i < 3; i++) {
            try {
              await entry.script(script);
            } on StateError catch (e) {
              // Rushing can leave a later target off the stage.
              if (!e.message.startsWith('No ')) rethrow;
              script.cancel();
            }
          }
        }, script: HurriedScript.new);
      });

      // A controller first asked for in dispose() throws; only a component that
      // was never used shows it.
      testWidgets('disposal without ever being used', (tester) async {
        await stage(tester, entry, (_, _) => tester.pump());
      });

      // Events of a finger that is still down go to where it landed, even once
      // that has been removed.
      testWidgets('disposal under a finger', (tester) async {
        for (final at in const [
          Alignment.center,
          Alignment(0, 0.5),
          Alignment(-0.5, -0.4),
        ]) {
          await stage(tester, entry, (script, _) async {
            await tester.pump(const Duration(milliseconds: 900));
            final box = tester.getRect(find.byKey(script.canvasKey));
            final finger = await tester.startGesture(at.withinRect(box));
            await finger.moveBy(const Offset(14, 9));
            await tester.pump(const Duration(milliseconds: 40));
            await tester.pumpWidget(const SizedBox());
            for (var i = 0; i < 5; i++) {
              await finger.moveBy(const Offset(12, -8));
            }
            await finger.up();
            await tester.pump();
          });
        }
      });

      testWidgets('disposal at any moment', (tester) async {
        for (final ms in const [20, 260, 700, 1100, 1700]) {
          await stage(tester, entry, (script, _) async {
            var left = ms;
            final canvas = script.canvasKey;
            await entry
                .script(
                  _Deadline(tester, canvas, () {
                    left -= 20;
                    if (left <= 0) throw const _Stop();
                  }),
                )
                .onError<_Stop>((_, _) {});
          });
        }
      });

      testWidgets('holds still while its scope is paused', (tester) async {
        final canvas = GlobalKey(), boundary = GlobalKey();
        Widget host({required bool paused}) => StageHost(
          entry: entry,
          canvasKey: canvas,
          boundaryKey: boundary,
          paused: paused,
        );
        await tester.pumpWidget(host(paused: false));
        await settle(tester, 400);
        // Shaders finish loading in real time, which only passes in here.
        await fingerprint(tester, boundary);
        await settle(tester, 50);
        await tester.pumpWidget(host(paused: true));
        await tester.pump();
        await tester.pump();
        final held = await fingerprint(tester, boundary);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 170));
        }
        expect(await fingerprint(tester, boundary), held);
        await tester.pumpWidget(host(paused: false));
        await settle(tester, 1000);
        if (entry.loops) {
          expect(await fingerprint(tester, boundary), isNot(held));
        }
        await tester.pumpWidget(const SizedBox());
        await settle(tester);
      });

      testWidgets('slowed down and sped up', (tester) async {
        for (final speed in const [0.1, 6.0]) {
          await stage(tester, entry, speed: speed, (script, _) async {
            try {
              await entry.script(script);
            } on StateError catch (e) {
              // At a tenth of the speed a later target may not be there yet.
              if (!e.message.startsWith('No ')) rethrow;
              script.cancel();
            }
          });
        }
      });

      testWidgets('right to left', (tester) async {
        await stage(tester, entry, direction: TextDirection.rtl, (
          script,
          _,
        ) async {
          try {
            await entry.script(script);
          } on StateError catch (e) {
            // A mirrored layout can put a target of the script elsewhere.
            if (!e.message.startsWith('No ')) rethrow;
            script.cancel();
          }
        });
      });

      testWidgets('reduced motion', (tester) async {
        await stage(tester, entry, reduceMotion: true, (script, _) async {
          await tester.pump(const Duration(milliseconds: 1500));
          await tester.pump();
          expect(
            tester.binding.hasScheduledFrame,
            isFalse,
            reason: 'animates by itself under reduced motion',
          );
          await entry.script(script);
        });
      });

      testWidgets('every knob at both ends', (tester) async {
        for (final top in const [false, true]) {
          final extremes = <String, Object>{
            for (final knob in entry.knobs)
              knob.id: switch (knob) {
                final RangeKnob k => top ? k.max : k.min,
                final ColorKnob k => top ? k.options.last : k.initial,
                final ChoiceKnob<Enum> k =>
                  top ? k.options.last : k.options.first,
                SwitchKnob() => top,
              },
          };
          await stage(tester, entry, knobs: KnobValues(entry.knobs, extremes), (
            script,
            _,
          ) async {
            try {
              await entry.script(script);
            } on StateError catch (e) {
              if (!e.message.startsWith('No ')) rethrow;
              script.cancel();
            }
          });
        }
      });

      testWidgets('small, large and with large text', (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        for (final (size, scale) in const [
          (Size(320, 568), 1.0),
          (Size(1024, 768), 1.0),
          (Size(393, 852), 1.4),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: child!,
              ),
              home: Material(
                child: entry.fullBleed
                    ? Builder(
                        builder: (context) =>
                            entry.demo(context, KnobValues(entry.knobs)),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Builder(
                            builder: (context) =>
                                entry.demo(context, KnobValues(entry.knobs)),
                          ),
                        ),
                      ),
              ),
            ),
          );
          await settle(tester, 1500);
        }
        await tester.pumpWidget(const SizedBox());
        await settle(tester);
      });

      testWidgets('tap targets are labelled and large enough', (tester) async {
        final semantics = tester.ensureSemantics();
        await stage(tester, entry, (script, _) async {
          await settle(tester, 2500);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        });
        semantics.dispose();
      });
    });
  }
}

class _Stop implements Exception {
  const _Stop();
}

class _Deadline extends PumpedScript {
  _Deadline(super.tester, super.canvasKey, this.check);
  final VoidCallback check;

  @override
  Future<void> wait(int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      try {
        check();
      } on _Stop {
        cancel();
        rethrow;
      }
    }
  }
}
