// What the motion graphics promise: stories that start, end and replay, scenes
// that keep the state of their children, and clocks that sleep.
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

Future<void> run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// A child with state that can be told apart.
class Tally extends StatefulWidget {
  const Tally(this.name, {super.key});
  final String name;

  @override
  State<Tally> createState() => _TallyState();
}

class _TallyState extends State<Tally> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _taps++),
    child: ColoredBox(
      color: const Color(0xFF335577),
      child: Center(child: Text('${widget.name} $_taps')),
    ),
  );
}

void main() {
  group('scene changes', () {
    final scenes = <String, Widget Function(Widget child, VoidCallback done)>{
      'IrisShutter': (c, done) => IrisShutter(onSettled: done, child: c),
      'TileTurn': (c, done) => TileTurn(onSettled: done, child: c),
      'BurnThrough': (c, done) => BurnThrough(onSettled: done, child: c),
      'TideChange': (c, done) => TideChange(onSettled: done, child: c),
    };
    for (final MapEntry(key: name, value: build) in scenes.entries) {
      testWidgets('$name keeps the state of the scene it brings in', (
        tester,
      ) async {
        var settled = 0;
        late ValueChanged<String> go;
        await tester.pumpWidget(
          host(
            Holder('one', (scene, set) {
              go = set;
              return build(Tally(scene, key: ValueKey(scene)), () => settled++);
            }),
          ),
        );
        await tester.pump();
        expect(tester.binding.hasScheduledFrame, isFalse);

        go('two');
        await run(tester, 300);
        expect(find.text('one 0'), findsOneWidget);
        // The scene that is arriving can be used at once.
        await tester.tap(find.text('two 0', skipOffstage: false));
        await run(tester, 4000);
        expect(find.text('one 0'), findsNothing);
        expect(find.text('two 1'), findsOneWidget);
        expect(settled, 1);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      testWidgets('$name survives a change of mind', (tester) async {
        var settled = 0;
        late ValueChanged<String> go;
        await tester.pumpWidget(
          host(
            Holder('one', (scene, set) {
              go = set;
              return build(Tally(scene, key: ValueKey(scene)), () => settled++);
            }),
          ),
        );
        for (final (scene, ms) in [
          ('two', 200),
          ('three', 1400),
          ('one', 90),
        ]) {
          go(scene);
          await run(tester, ms);
        }
        go('four');
        await run(tester, 7000);
        expect(find.byType(Tally), findsOneWidget);
        expect(find.text('four 0'), findsOneWidget);
        expect(settled, greaterThan(0));
      });

      testWidgets('$name swaps at once with reduced motion', (tester) async {
        var settled = 0;
        late ValueChanged<String> go;
        await tester.pumpWidget(
          reduced(
            host(
              Holder('one', (scene, set) {
                go = set;
                return build(
                  Tally(scene, key: ValueKey(scene)),
                  () => settled++,
                );
              }),
            ),
          ),
        );
        go('two');
        await tester.pump();
        await tester.pump();
        expect(find.text('two 0'), findsOneWidget);
        expect(find.text('one 0'), findsNothing);
        expect(settled, 1);
      });
    }
  });

  group('compositions', () {
    final stories =
        <String, (Widget Function(Object? replay, VoidCallback), int)>{
          'Daybreak': ((r, done) => Daybreak(replay: r, onArrived: done), 9500),
          'Genesis': (
            (r, done) => Genesis(
              replay: r,
              onArrived: done,
              particles: 200,
              loop: false,
            ),
            5600,
          ),
          'TitleSequence': (
            (r, done) => TitleSequence(
              words: const ['Go', 'on'],
              replay: r,
              onArrived: done,
            ),
            4700,
          ),
          'PlanetDance': (
            (r, done) => PlanetDance(replay: r, onArrived: done),
            10700,
          ),
          'DeepField': (
            (r, done) => DeepField(replay: r, onArrived: done),
            9500,
          ),
        };
    for (final MapEntry(key: name, value: (build, length)) in stories.entries) {
      testWidgets('$name arrives once, and again when replayed', (
        tester,
      ) async {
        var arrived = 0;
        late ValueChanged<int> replay;
        await tester.pumpWidget(
          host(
            Holder(0, (n, set) {
              replay = set;
              return build(n, () => arrived++);
            }),
          ),
        );
        await run(tester, length - 200);
        expect(arrived, 0);
        await run(tester, 2000);
        expect(arrived, 1);
        replay(1);
        await run(tester, length - 200);
        expect(arrived, 1);
        await run(tester, 600);
        expect(arrived, 2);
        // Interrupted in the middle, it starts over and still ends once.
        replay(2);
        await run(tester, 1500);
        replay(3);
        await run(tester, length + 400);
        expect(arrived, 3);
      });

      testWidgets('$name shows its end with reduced motion', (tester) async {
        var arrived = 0;
        await tester.pumpWidget(reduced(host(build(0, () => arrived++))));
        // Nested scenes come to rest one after another.
        await run(tester, 60);
        expect(arrived, 1);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }

    testWidgets('TitleSequence sleeps on its last frame', (tester) async {
      await tester.pumpWidget(host(const TitleSequence(words: ['Go', 'on'])));
      await run(tester, 6000);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a new size in the middle is taken in stride', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      for (final (build, _) in stories.values) {
        tester.view.physicalSize = const Size(393, 852);
        await tester.pumpWidget(host(build(0, () {})));
        await run(tester, 1500);
        tester.view.physicalSize = const Size(852, 393);
        await run(tester, 1500);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('interaction', () {
    testWidgets('StringHarp reports every string a strum crosses', (
      tester,
    ) async {
      final plucked = <int>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 330,
            height: 300,
            child: StringHarp(
              strings: 5,
              onPluck: (i, force) {
                expect(force, inInclusiveRange(0, 1));
                plucked.add(i);
              },
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(StringHarp));
      final finger = await tester.startGesture(
        box.centerLeft + const Offset(4, 0),
      );
      for (var i = 0; i < 40; i++) {
        await finger.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      expect(plucked, [0, 1, 2, 3, 4]);
      await run(tester, 8000);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('ElasticPicture leaves taps to its child', (tester) async {
      var released = 0;
      await tester.pumpWidget(
        host(
          ElasticPicture(
            onReleased: () => released++,
            child: const Tally('sheet'),
          ),
        ),
      );
      await tester.tap(find.text('sheet 0'));
      await tester.pump();
      expect(find.text('sheet 1'), findsOneWidget);
      await tester.drag(find.byType(ElasticPicture), const Offset(90, 40));
      expect(released, 2);
      await run(tester, 8000);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('LightPainting follows several fingers and fades', (
      tester,
    ) async {
      var strokes = 0;
      await tester.pumpWidget(
        host(
          LightPainting(
            life: const Duration(milliseconds: 600),
            onStroke: () => strokes++,
          ),
        ),
      );
      final a = await tester.startGesture(const Offset(100, 100), pointer: 1);
      final b = await tester.startGesture(const Offset(300, 300), pointer: 2);
      for (var i = 0; i < 12; i++) {
        await a.moveBy(const Offset(9, 5));
        await b.moveBy(const Offset(-7, 6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.cancel();
      expect(strokes, 2);
      await run(tester, 3000);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('CrtScreen takes no touches while it is off', (tester) async {
      late ValueChanged<bool> power;
      await tester.pumpWidget(
        host(
          Holder(true, (on, set) {
            power = set;
            return CrtScreen(on: on, child: const Tally('tube'));
          }),
        ),
      );
      await tester.tap(find.text('tube 0'));
      await tester.pump();
      power(false);
      await run(tester, 1000);
      await tester.tap(find.text('tube 1'), warnIfMissed: false);
      await run(tester, 100);
      expect(find.text('tube 1'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('GlitchBurst reports when the picture is whole', (
      tester,
    ) async {
      var whole = 0;
      late ValueChanged<int> fault;
      await tester.pumpWidget(
        host(
          Holder(0, (n, set) {
            fault = set;
            return GlitchBurst(
              trigger: n,
              onSettled: () => whole++,
              child: const Tally('signal'),
            );
          }),
        ),
      );
      fault(1);
      await run(tester, 1200);
      expect(whole, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('BorderBeam fades out before it stops', (tester) async {
      late ValueChanged<bool> work;
      await tester.pumpWidget(
        host(
          Holder(true, (on, set) {
            work = set;
            return BorderBeam(
              active: on,
              child: const SizedBox(width: 200, height: 90),
            );
          }),
        ),
      );
      await run(tester, 900);
      work(false);
      await run(tester, 100);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await run(tester, 700);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('scenes stop their clock off screen', (tester) async {
      late ValueChanged<bool> show;
      await tester.pumpWidget(
        host(
          Holder(true, (on, set) {
            show = set;
            return TickerMode(enabled: on, child: const Genesis(particles: 50));
          }),
        ),
      );
      await run(tester, 200);
      expect(tester.binding.hasScheduledFrame, isTrue);
      show(false);
      await run(tester, 100);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
