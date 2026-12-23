// Contracts of the domain components: callbacks, interruption and results.
import 'package:flutter/material.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host.dart';

void main() {
  group('finance', () {
    testWidgets('TransferFlow resolves once, and only for a result', (
      tester,
    ) async {
      var resolved = 0;
      Widget flow(TransferPhase phase) => host(
        TransferFlow(
          phase: phase,
          from: const SizedBox(),
          to: const SizedBox(),
          onResolved: () => resolved++,
        ),
      );
      await tester.pumpWidget(flow(TransferPhase.sending));
      await tester.pump(const Duration(seconds: 20));
      expect(resolved, 0, reason: 'sending never turns into success by itself');
      await tester.pumpWidget(flow(TransferPhase.success));
      await tester.pumpAndSettle();
      expect(resolved, 1);
    });

    testWidgets('ScanFrame reports a lock and can search again', (
      tester,
    ) async {
      var locked = 0;
      Widget frame(Rect? found) => host(
        ScanFrame(
          found: found,
          onLocked: () => locked++,
          child: const SizedBox.square(dimension: 300),
        ),
      );
      await tester.pumpWidget(frame(null));
      await tester.pump(const Duration(seconds: 3));
      expect(locked, 0);
      await tester.pumpWidget(frame(const Rect.fromLTRB(0.4, 0.4, 0.6, 0.6)));
      await tester.pumpAndSettle();
      expect(locked, 1);
      await tester.pumpWidget(frame(null));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('CoinJar goes to sleep once the coins have settled', (
      tester,
    ) async {
      await tester.pumpWidget(host(const CoinJar(count: 5)));
      await tester.pumpWidget(host(const CoinJar(count: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle(
        const Duration(milliseconds: 16),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 15),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('WalletStack draws a card and puts it back', (tester) async {
      final picks = <int?>[];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (card, set) => SizedBox(
              width: 300,
              child: WalletStack(
                selected: card,
                onSelected: (i) {
                  picks.add(i);
                  set(i);
                },
                cards: [
                  for (final name in ['one', 'two', 'three'])
                    Align(alignment: Alignment.topCenter, child: Text(name)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('two'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('two'));
      await tester.pumpAndSettle();
      expect(picks, [1, null]);
    });
  });

  group('travel', () {
    testWidgets('CompassDial takes the short way across north', (tester) async {
      Widget dial(double heading) => host(CompassDial(heading: heading));
      await tester.pumpWidget(dial(350));
      await tester.pumpWidget(dial(10));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final shown = int.parse(
          tester
              .widget<Text>(find.textContaining('°'))
              .data!
              .replaceAll('°', ''),
        );
        expect(shown >= 345 || shown <= 30, isTrue, reason: 'passed $shown°');
      }
    });

    testWidgets('SplitFlap settles on the newest of several texts', (
      tester,
    ) async {
      var settled = 0;
      Widget board(String text) =>
          host(SplitFlap(text: text, columns: 6, onSettled: () => settled++));
      await tester.pumpWidget(board('OSLO'));
      await tester.pumpWidget(board('PARIS'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpWidget(board('ROME'));
      await tester.pumpAndSettle();
      expect(settled, 1);
      expect(find.bySemanticsLabel('ROME'), findsOneWidget);
    });
  });

  group('messaging', () {
    Future<List<String>> record(
      WidgetTester tester,
      Future<void> Function(TestGesture gesture) act,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        host(
          VoiceRecorder(
            onStart: () => log.add('start'),
            onSend: (d) => log.add('send ${d.inMilliseconds >= 400}'),
            onCancel: () => log.add('cancel'),
            child: const Text('Message'),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.mic_rounded)),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await act(gesture);
      await tester.pumpAndSettle();
      return log;
    }

    testWidgets('VoiceRecorder sends when released', (tester) async {
      final log = await record(tester, (g) => g.up());
      expect(log, ['start', 'send true']);
    });

    testWidgets('VoiceRecorder cancels on a slide, once', (tester) async {
      final log = await record(tester, (g) async {
        await g.moveBy(const Offset(-130, 0));
        await tester.pump();
        await g.up();
      });
      expect(log, ['start', 'cancel']);
    });

    testWidgets('VoiceRecorder locks, outlives the finger, then sends', (
      tester,
    ) async {
      final log = await record(tester, (g) async {
        await g.moveBy(const Offset(0, -90));
        await tester.pump();
        await g.up();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      });
      expect(log, ['start', 'send true']);
    });

    testWidgets('ReactionPicker toggles, and a tap outside changes nothing', (
      tester,
    ) async {
      final picks = <int?>[];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (value, set) => ReactionPicker(
              selected: value,
              onSelected: (i) {
                picks.add(i);
                set(i);
              },
              labels: const ['Love', 'Wow'],
              reactions: const [Icon(Icons.favorite), Icon(Icons.star)],
              child: const Text('Hello there, message'),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.longPress(find.text('Hello there, message'));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tapAt(const Offset(20, 580));
      await tester.pumpAndSettle();
      expect(picks, isEmpty);
      await open();
      await tester.tap(find.byIcon(Icons.star));
      await tester.pumpAndSettle();
      await open();
      await tester.tap(find.byIcon(Icons.star).last);
      await tester.pumpAndSettle();
      expect(picks, [1, null]);
    });

    testWidgets('StoryPlayer advances, pauses while held and finishes once', (
      tester,
    ) async {
      final seen = <int>[];
      var finished = 0;
      await tester.pumpWidget(
        host(
          StoryPlayer(
            count: 2,
            storyDuration: const Duration(seconds: 1),
            onChanged: seen.add,
            onFinished: () => finished++,
            builder: (context, i) => Text('story $i'),
          ),
        ),
      );
      final hold = await tester.startGesture(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 5));
      expect(seen, isEmpty, reason: 'held stories wait');
      await hold.up();
      await tester.pumpAndSettle();
      expect(seen, [1]);
      expect(finished, 1);
    });
  });

  group('media', () {
    testWidgets('WaveformScrubber seeks to where it is touched', (
      tester,
    ) async {
      var at = 0.0;
      var ended = 0;
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 400,
            child: WaveformScrubber(
              samples: const [0.2, 0.8, 0.5],
              position: at,
              onSeek: (v) => at = v,
              onSeekEnd: () => ended++,
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(WaveformScrubber));
      await tester.dragFrom(
        box.centerLeft + const Offset(40, 0),
        const Offset(260, 0),
      );
      expect(at, closeTo(0.75, 0.01));
      expect(ended, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('VinylPlayer and SpectrumBars rest when silent', (
      tester,
    ) async {
      Widget player({required bool on}) => host(
        Column(
          children: [
            VinylPlayer(playing: on, cover: const SizedBox.expand()),
            SpectrumBars(levels: List.filled(8, on ? 0.9 : 0)),
          ],
        ),
      );
      await tester.pumpWidget(player(on: true));
      await tester.pump(const Duration(seconds: 5));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(player(on: false));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
