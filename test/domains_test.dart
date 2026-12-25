// Contracts of the domain components: callbacks, interruption and results.
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  group('learning', () {
    testWidgets('QuizChoices takes one answer', (tester) async {
      final chosen = <int>[];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (v, set) => QuizChoices(
              options: const ['Lima', 'Quito', 'Bogota'],
              correct: 1,
              chosen: v,
              onChosen: (i) {
                chosen.add(i);
                set(i);
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Lima'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Quito'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(chosen, [0]);
    });

    testWidgets('WordBank moves words into the sentence and back', (
      tester,
    ) async {
      var now = <int>[];
      await tester.pumpWidget(
        host(
          Holder<List<int>>(const [], (v, set) {
            now = v;
            return WordBank(
              words: const ['cat', 'the', 'sleeps'],
              sentence: v,
              onChanged: set,
            );
          }),
        ),
      );
      await tester.tap(find.text('the').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('cat').last);
      await tester.pumpAndSettle();
      expect(now, [1, 0]);
      await tester.tap(find.text('the').last);
      await tester.pumpAndSettle();
      expect(now, [0]);
    });

    testWidgets('StrokeGuide completes only when the stroke is followed', (
      tester,
    ) async {
      var strokes = 0;
      var completed = 0;
      await tester.pumpWidget(
        host(
          StrokeGuide(
            size: 200,
            demonstrate: false,
            strokes: [
              Path()
                ..moveTo(0.2, 0.5)
                ..lineTo(0.8, 0.5),
            ],
            onStroke: (_) => strokes++,
            onCompleted: () => completed++,
          ),
        ),
      );
      final box = tester.getTopLeft(find.byType(StrokeGuide));
      Future<void> trace(double toX) async {
        final g = await tester.startGesture(box + const Offset(40, 100));
        for (var x = 45.0; x <= toX; x += 5) {
          await g.moveTo(box + Offset(x, 100));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await tester.pumpAndSettle();
      }

      await trace(90);
      expect(completed, 0, reason: 'half a stroke is not a stroke');
      await trace(165);
      expect((strokes, completed), (1, 1));
    });
  });

  group('wellness', () {
    testWidgets('BreathingBloom goes through its phases and stops', (
      tester,
    ) async {
      final phases = <BreathPhase>[];
      Widget bloom({required bool running}) => host(
        BreathingBloom(
          running: running,
          inhale: const Duration(milliseconds: 400),
          hold: const Duration(milliseconds: 200),
          exhale: const Duration(milliseconds: 400),
          rest: const Duration(milliseconds: 200),
          onPhase: phases.add,
        ),
      );
      await tester.pumpWidget(bloom(running: true));
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(phases.toSet(), containsAll(BreathPhase.values));
      await tester.pumpWidget(bloom(running: false));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('PulseTrace beats at its rate', (tester) async {
      var beats = 0;
      Widget pulse({required bool running}) =>
          host(PulseTrace(rate: 120, running: running, onBeat: () => beats++));
      await tester.pumpWidget(pulse(running: true));
      for (var i = 0; i < 625; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(beats, closeTo(20, 1));
      await tester.pumpWidget(pulse(running: false));
      for (var i = 0; i < 700; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('productivity', () {
    testWidgets('FoldingCalendar folds by drag and by button', (tester) async {
      var open = true;
      await tester.pumpWidget(
        host(
          Holder<bool>(true, (v, set) {
            open = v;
            return FoldingCalendar(
              month: DateTime(2025, 5),
              selected: DateTime(2025, 5, 14),
              onSelected: (_) {},
              expanded: v,
              onExpandedChanged: set,
            );
          }),
        ),
      );
      final tall = tester.getSize(find.byType(FoldingCalendar)).height;
      await tester.drag(find.text('14'), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(open, isFalse);
      final short = tester.getSize(find.byType(FoldingCalendar)).height;
      expect(tall - short, closeTo(44 * 4, 1));
      expect(find.text('14'), findsOneWidget);
      expect(find.text('28'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Show whole month'));
      await tester.pumpAndSettle();
      expect(open, isTrue);
    });

    testWidgets('FoldingCalendar lays out months of four to six weeks', (
      tester,
    ) async {
      for (final (month, weeks) in [
        (DateTime(2027, 2), 4),
        (DateTime(2025, 5), 5),
        (DateTime(2025, 6), 6),
      ]) {
        await tester.pumpWidget(
          host(
            FoldingCalendar(
              key: ValueKey(month),
              month: month,
              selected: month,
              onSelected: (_) {},
              expanded: true,
              onExpandedChanged: (_) {},
            ),
          ),
        );
        final first = tester.getCenter(find.text('1')).dy;
        final days = DateTime(month.year, month.month + 1, 0).day;
        final last = tester.getCenter(find.text('$days')).dy;
        expect(last - first, closeTo(44.0 * (weeks - 1), 1));
      }
    });

    testWidgets('SpringReorder reports the new order once', (tester) async {
      final orders = <List<int>>[];
      await tester.pumpWidget(
        host(
          Holder<List<int>>(
            const [0, 1, 2],
            (v, set) => SpringReorder(
              order: v,
              labels: const {0: 'a', 1: 'b', 2: 'c'},
              itemBuilder: (_, id) => Text('row $id'),
              onReorder: (o) {
                orders.add(o);
                set(o);
              },
            ),
          ),
        ),
      );
      final g = await tester.startGesture(tester.getCenter(find.text('row 0')));
      await tester.pump(const Duration(milliseconds: 600));
      await g.moveBy(const Offset(0, 70));
      await tester.pump(const Duration(milliseconds: 100));
      await g.moveBy(const Offset(0, 68));
      await tester.pump(const Duration(milliseconds: 100));
      expect(orders, isEmpty, reason: 'nothing is decided until the drop');
      await g.up();
      await tester.pumpAndSettle();
      expect(orders, [
        [1, 2, 0],
      ]);
      expect(
        tester.getCenter(find.text('row 0')).dy,
        greaterThan(tester.getCenter(find.text('row 2')).dy),
      );
    });

    testWidgets('FocusDial runs down, pauses and finishes once', (
      tester,
    ) async {
      var finished = 0;
      Widget dial({required bool running}) => host(
        FocusDial(
          minutes: 10,
          onChanged: (_) {},
          running: running,
          onFinished: () => finished++,
          minute: const Duration(milliseconds: 100),
        ),
      );
      await tester.pumpWidget(dial(running: false));
      expect(find.text('10:00'), findsOneWidget);
      await tester.pumpWidget(dial(running: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(dial(running: false));
      await tester.pumpAndSettle();
      expect(find.text('5:00'), findsOneWidget);
      expect(finished, 0);
      await tester.pumpWidget(dial(running: true));
      await tester.pumpAndSettle();
      expect(finished, 1);
      expect(find.text('0:00'), findsOneWidget);
    });

    testWidgets('StreakFlame sleeps once it has gone out', (tester) async {
      await tester.pumpWidget(host(const StreakFlame(lit: true)));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(host(const StreakFlame(lit: false)));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('gaming', () {
    testWidgets('PrizeWheel stops on the result it was given', (tester) async {
      final key = GlobalKey<PrizeWheelState>();
      final won = <int>[];
      var ticks = 0;
      await tester.pumpWidget(
        host(
          PrizeWheel(
            key: key,
            slices: const [
              PrizeSlice('a', Colors.red),
              PrizeSlice('b', Colors.blue),
              PrizeSlice('c', Colors.green),
              PrizeSlice('d', Colors.amber),
            ],
            onStopped: won.add,
            onTick: () => ticks++,
          ),
        ),
      );
      for (final i in [2, 0, 3, 3]) {
        key.currentState!.spinTo(i);
        await tester.pump(const Duration(milliseconds: 300));
        // A second call in mid-spin must not change the outcome.
        key.currentState!.spinTo(1);
        await tester.pumpAndSettle();
      }
      expect(won, [2, 0, 3, 3]);
      expect(ticks, greaterThan(20));
    });

    testWidgets('TreasureChest can be shut while it opens', (tester) async {
      var opened = 0;
      Widget chest({required bool open}) => host(
        TreasureChest(
          open: open,
          reward: const Text('gem'),
          onOpened: () => opened++,
        ),
      );
      await tester.pumpWidget(chest(open: false));
      await tester.pumpWidget(chest(open: true));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(chest(open: false));
      await tester.pumpAndSettle();
      expect(opened, 0);
      expect(find.text('gem'), findsNothing);
      await tester.pumpWidget(chest(open: true));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(find.text('gem'), findsOneWidget);
    });

    testWidgets('LevelBar reports every level it passes', (tester) async {
      final levels = <int>[];
      Widget bar(int points) =>
          host(LevelBar(points: points, onLevelUp: levels.add));
      await tester.pumpWidget(bar(150));
      await tester.pumpWidget(bar(420));
      await tester.pumpAndSettle();
      expect(levels, [3, 4, 5]);
      expect(find.text('5'), findsOneWidget);
      await tester.pumpWidget(bar(80));
      await tester.pumpAndSettle();
      expect(levels, [3, 4, 5], reason: 'losing points is no level up');
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('LevelBar works with reduced motion', (tester) async {
      final levels = <int>[];
      Widget bar(int points) =>
          reduced(host(LevelBar(points: points, onLevelUp: levels.add)));
      await tester.pumpWidget(bar(150));
      await tester.pumpWidget(bar(320));
      await tester.pump();
      expect(levels, [3, 4]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Leaderboard ranks by score, also when interrupted', (
      tester,
    ) async {
      Widget board(int a, int b, int c) => host(
        Leaderboard(
          entries: [
            LeaderboardEntry(id: 'a', name: 'Ann', score: a),
            LeaderboardEntry(id: 'b', name: 'Ben', score: b),
            LeaderboardEntry(id: 'c', name: 'Cat', score: c),
          ],
        ),
      );
      List<String> order() => ['Ann', 'Ben', 'Cat']
        ..sort(
          (x, y) => tester
              .getCenter(find.text(x))
              .dy
              .compareTo(tester.getCenter(find.text(y)).dy),
        );
      await tester.pumpWidget(board(3, 2, 1));
      expect(order(), ['Ann', 'Ben', 'Cat']);
      await tester.pumpWidget(board(3, 2, 9));
      await tester.pump(const Duration(milliseconds: 400));
      final before = tester.getCenter(find.text('Cat')).dy;
      await tester.pumpWidget(board(3, 20, 9));
      expect(
        tester.getCenter(find.text('Cat')).dy,
        closeTo(before, 0.5),
        reason: 'a new round starts from where rows are',
      );
      await tester.pumpAndSettle();
      expect(order(), ['Ben', 'Cat', 'Ann']);
    });
  });

  group('security', () {
    testWidgets('FingerprintScan never resolves by itself', (tester) async {
      var resolved = 0;
      Widget scan(ScanPhase phase) =>
          host(FingerprintScan(phase: phase, onResolved: () => resolved++));
      await tester.pumpWidget(scan(ScanPhase.scanning));
      await tester.pump(const Duration(seconds: 30));
      expect(resolved, 0);
      expect(find.bySemanticsLabel('Reading fingerprint'), findsOneWidget);
      await tester.pumpWidget(scan(ScanPhase.rejected));
      await tester.pumpAndSettle();
      expect(resolved, 1);
      expect(find.bySemanticsLabel('Not recognised'), findsOneWidget);
    });

    testWidgets('FaceScanRing closes only when told', (tester) async {
      var completed = 0;
      Widget ring({required bool complete}) => host(
        FaceScanRing(
          captured: List.filled(8, true),
          complete: complete,
          onCompleted: () => completed++,
          child: const SizedBox(),
        ),
      );
      await tester.pumpWidget(ring(complete: false));
      await tester.pump(const Duration(seconds: 5));
      expect(completed, 0, reason: 'a full ring is not a confirmed scan');
      await tester.pumpWidget(ring(complete: true));
      await tester.pumpAndSettle();
      expect(completed, 1);
    });

    testWidgets('PadlockMorph stays locked when refused', (tester) async {
      final handle = tester.ensureSemantics();
      Widget lock({required bool locked, required int refusals}) =>
          host(PadlockMorph(locked: locked, refusals: refusals));
      await tester.pumpWidget(lock(locked: true, refusals: 0));
      await tester.pumpWidget(lock(locked: true, refusals: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byType(PadlockMorph)),
        isSemantics(label: 'Lock', value: 'Locked'),
      );
      handle.dispose();
    });

    testWidgets('SpoilerVeil keeps hidden text from screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (v, set) => SpoilerVeil(
              revealed: v,
              onChanged: set,
              child: const Text('secret'),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('secret')), findsNothing);
      await tester.tap(find.byType(SpoilerVeil));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('secret')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      handle.dispose();
    });
  });

  group('assistant', () {
    testWidgets('VoiceOrb polls the level only while someone talks', (
      tester,
    ) async {
      var asked = 0;
      Widget orb(OrbState state) => host(
        VoiceOrb(
          state: state,
          level: () {
            asked++;
            return 0.5;
          },
        ),
      );
      await tester.pumpWidget(orb(OrbState.thinking));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(asked, 0);
      await tester.pumpWidget(orb(OrbState.listening));
      await tester.pump(const Duration(milliseconds: 100));
      expect(asked, greaterThan(0));
    });

    testWidgets('StreamingText shows everything, then settles once', (
      tester,
    ) async {
      var settled = 0;
      Widget text(String s, {bool streaming = true}) => host(
        StreamingText(
          text: s,
          streaming: streaming,
          onSettled: () => settled++,
        ),
      );
      String shown() => tester
          .widget<RichText>(
            find.descendant(
              of: find.byType(StreamingText),
              matching: find.byType(RichText),
            ),
          )
          .text
          .toPlainText(includePlaceholders: false);
      await tester.pumpWidget(text('One two'));
      await tester.pump(const Duration(milliseconds: 50));
      expect('One two'.startsWith(shown()), isTrue);
      await tester.pumpWidget(text('One two three  four'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(settled, 0);
      await tester.pumpWidget(
        text('One two three  four\nfive', streaming: false),
      );
      await tester.pumpAndSettle();
      expect(shown(), 'One two three  four\nfive');
      expect(settled, 1);
      // A different answer starts over.
      await tester.pumpWidget(text('Another answer', streaming: false));
      await tester.pumpAndSettle();
      expect(shown(), 'Another answer');
      expect(settled, 2);
    });

    testWidgets('AgentSteps stops ticking when nothing runs', (tester) async {
      Widget steps(StepStatus second) => host(
        AgentSteps(
          steps: [
            const AgentStep('One', StepStatus.done),
            AgentStep('Two', second, detail: 'Because'),
          ],
        ),
      );
      await tester.pumpWidget(steps(StepStatus.running));
      await tester.pump(const Duration(seconds: 3));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(steps(StepStatus.failed));
      await tester.pumpAndSettle();
      expect(find.text('Because'), findsOneWidget);
      await tester.pumpWidget(steps(StepStatus.done));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('home', () {
    testWidgets('ThermostatDial snaps to its step and stays in range', (
      tester,
    ) async {
      final set = <double>[];
      await tester.pumpWidget(
        host(
          Holder<double>(
            20,
            (v, change) => ThermostatDial(
              target: v,
              current: 20,
              onChanged: (t) {
                set.add(t);
                change(t);
              },
            ),
          ),
        ),
      );
      final c = tester.getCenter(find.byType(ThermostatDial));
      final g = await tester.startGesture(c + const Offset(0, -120));
      for (var i = 1; i <= 60; i++) {
        await g.moveTo(c + Offset.fromDirection(-1.5708 + i * 0.06, 120));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(set.last, 30);
      expect(set.every((t) => (t * 2) == (t * 2).roundToDouble()), isTrue);
    });

    testWidgets('PullLamp clicks once per pull, and only if pulled enough', (
      tester,
    ) async {
      final states = <bool>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 320,
            height: 400,
            child: Holder<bool>(
              false,
              (v, set) => PullLamp(
                on: v,
                onChanged: (on) {
                  states.add(on);
                  set(on);
                },
              ),
            ),
          ),
        ),
      );
      final grip =
          tester.getTopLeft(find.byType(PullLamp)) + const Offset(194, 226);
      Future<void> pull(double by) async {
        final g = await tester.startGesture(grip);
        for (var i = 1; i <= 8; i++) {
          await g.moveTo(grip + Offset(0, by * i / 8));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await tester.pumpAndSettle();
      }

      await pull(26);
      expect(states, isEmpty);
      await pull(60);
      expect(states, [true]);
      await pull(60);
      expect(states, [true, false]);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('WindowBlinds follow the finger', (tester) async {
      var now = 1.0;
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 300,
            height: 300,
            child: Holder<double>(1, (v, set) {
              now = v;
              return WindowBlinds(
                lowered: v,
                onLoweredChanged: set,
                child: const SizedBox.expand(),
              );
            }),
          ),
        ),
      );
      await tester.drag(find.byType(WindowBlinds), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(now, closeTo(0.5, 0.08));
    });
  });

  group('charts', () {
    testWidgets('DonutChart selects and clears a slice', (tester) async {
      final picked = <int?>[];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (v, set) => DonutChart(
              size: 200,
              slices: const [
                DonutSlice('Half', 50, Colors.blue),
                DonutSlice('Other half', 50, Colors.orange),
              ],
              selected: v,
              onSelected: (i) {
                picked.add(i);
                set(i);
              },
              center: (_, slice) => Text(slice?.label ?? 'All'),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(DonutChart));
      // The right-hand half of the ring is the first slice.
      final onRing = Offset(box.center.dx + 86, box.center.dy);
      await tester.tapAt(onRing);
      await tester.pumpAndSettle();
      expect(find.text('Half'), findsOneWidget);
      await tester.tapAt(onRing);
      await tester.pumpAndSettle();
      expect(picked, [0, null]);
    });

    testWidgets('TrendChart scrubs to the nearest point and lets go', (
      tester,
    ) async {
      final seen = <int?>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 300,
            child: TrendChart(
              values: const [1, 4, 2, 8, 5],
              labels: const ['M', 'T', 'W', 'T', 'F'],
              header: (_, i) => Text('at $i'),
              onScrub: seen.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(TrendChart));
      final g = await tester.startGesture(
        Offset(box.left + 12, box.bottom - 70),
      );
      for (var i = 1; i <= 12; i++) {
        await g.moveTo(Offset(box.left + 12 + i * 23, box.bottom - 70));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(seen.whereType<int>().last, 4);
      await g.up();
      await tester.pumpAndSettle();
      expect(seen.last, isNull);
    });
  });

  testWidgets('components with list defaults work as constants', (
    tester,
  ) async {
    const widgets = [
      StreakFlame(lit: false),
      LevelBar(points: 10),
      BreathingBloom(running: false),
      VoiceOrb(state: OrbState.idle),
      RadarMorph(axes: ['a', 'b', 'c'], values: [1, 0.5, 0.2]),
    ];
    for (final w in widgets) {
      await tester.pumpWidget(host(w));
      expect(tester.takeException(), isNull);
    }
  });
}
