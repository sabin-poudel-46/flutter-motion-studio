// Contracts of the reading, writing and publishing components: callbacks,
// interruption, results and what assistive technology is told.
import 'package:flutter/semantics.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

const _still = Duration(milliseconds: 100);

void main() {
  group('reading', () {
    Widget curl(List<int> seen, {int start = 0}) => host(
      Holder<int>(
        start,
        (page, set) => SizedBox(
          width: 300,
          height: 400,
          child: PageCurl(
            itemCount: 3,
            index: page,
            onChanged: (i) {
              seen.add(i);
              set(i);
            },
            itemBuilder: (context, i) => Text('page $i'),
          ),
        ),
      ),
    );

    testWidgets('PageCurl falls back when let go early', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(curl(seen));
      final box = tester.getRect(find.byType(PageCurl));
      await tester.timedDragFrom(
        box.bottomRight - const Offset(10, 10),
        const Offset(-50, 0),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(seen, isEmpty);
      expect(find.text('page 0'), findsOneWidget);
      expect(find.text('page 1'), findsNothing);
    });

    testWidgets(
      'PageCurl turns on a drag, back on a tap, and stops at the ends',
      (tester) async {
        final seen = <int>[];
        await tester.pumpWidget(curl(seen));
        final box = tester.getRect(find.byType(PageCurl));
        await tester.timedDragFrom(
          box.bottomRight - const Offset(10, 10),
          const Offset(-200, 0),
          const Duration(milliseconds: 600),
        );
        expect(seen, isEmpty, reason: 'reports when the page has landed');
        await tester.pumpAndSettle();
        expect(seen, [1]);
        await tester.tapAt(box.centerLeft + const Offset(20, 0));
        await tester.pumpAndSettle();
        expect(seen, [1, 0]);
        await tester.tapAt(box.centerLeft + const Offset(20, 0));
        await tester.pumpAndSettle();
        expect(seen, [1, 0], reason: 'nothing comes before the first page');
      },
    );

    testWidgets('PageCurl keeps up with rapid taps', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(curl(seen));
      final edge =
          tester.getRect(find.byType(PageCurl)).centerRight -
          const Offset(20, 0);
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(edge);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
      expect(seen, [1, 2]);
      expect(find.text('page 2'), findsOneWidget);
    });

    testWidgets('PageCurl follows its index without reporting it', (
      tester,
    ) async {
      final seen = <int>[];
      Widget at(int i) => host(
        SizedBox(
          width: 300,
          height: 400,
          child: PageCurl(
            itemCount: 5,
            index: i,
            onChanged: seen.add,
            itemBuilder: (context, i) => Text('page $i'),
          ),
        ),
      );
      await tester.pumpWidget(at(0));
      await tester.pumpWidget(at(1));
      await tester.pumpAndSettle();
      expect(find.text('page 1'), findsOneWidget);
      await tester.pumpWidget(at(4));
      await tester.pump();
      expect(find.text('page 4'), findsOneWidget);
      expect(seen, isEmpty);
    });

    testWidgets('PageCurl turns pages from a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final seen = <int>[];
      await tester.pumpWidget(reduced(curl(seen)));
      final node = find.semantics.byValue('Page 1 of 3');
      expect(node, findsOne);
      tester.semantics.increase(node);
      await tester.pump();
      expect(seen, [1]);
      expect(find.semantics.byValue('Page 2 of 3'), findsOne);
      handle.dispose();
    });

    testWidgets('BookOpen reports opening once, not when shut midway', (
      tester,
    ) async {
      var opened = 0;
      Widget book(bool open) => host(
        BookOpen(
          open: open,
          onOpened: () => opened++,
          cover: const SizedBox(),
          page: const Text('one'),
        ),
      );
      await tester.pumpWidget(book(false));
      await tester.pumpWidget(book(true));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(book(false));
      await tester.pumpAndSettle();
      expect(opened, 0);
      await tester.pumpWidget(book(true));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('HighlightText marks whole words by holding and dragging', (
      tester,
    ) async {
      const text = 'alpha beta gamma delta';
      final marks = <TextMark>[];
      await tester.pumpWidget(
        host(
          Holder<List<TextMark>>(
            const [],
            (now, set) => HighlightText(
              text: text,
              style: const TextStyle(fontSize: 20),
              marks: now,
              onMark: (m) {
                marks.add(m);
                set([...now, m]);
              },
              onMarkTap: (m) => set([...now]..remove(m)),
            ),
          ),
        ),
      );
      final at = tester.getRect(find.byType(HighlightText));
      Offset char(int i) =>
          at.topLeft + Offset(at.width * (i + 0.5) / text.length, 10);
      final finger = await tester.startGesture(char(7));
      await tester.pump(const Duration(milliseconds: 600));
      await finger.moveTo(char(13));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(marks.single.start, 6);
      expect(
        text.substring(marks.single.start, marks.single.end),
        'beta gamma',
      );
      await tester.tapAt(char(8));
      await tester.pumpAndSettle();
      expect(
        tester.widget<HighlightText>(find.byType(HighlightText)).marks,
        isEmpty,
      );
    });

    testWidgets('ReadAlongText names the tapped word and keeps it in view', (
      tester,
    ) async {
      final text = List.generate(120, (i) => 'word$i').join(' ');
      int? tapped;
      Widget along(int? word) => host(
        SizedBox(
          width: 300,
          child: ReadAlongText(
            text: text,
            word: word,
            height: 120,
            onWordTap: (i) => tapped = i,
          ),
        ),
      );
      await tester.pumpWidget(along(null));
      await tester.tapAt(
        tester.getTopLeft(find.byType(ReadAlongText)) + const Offset(8, 8),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped, 0);
      await tester.pumpWidget(along(80));
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scroll.position.pixels, greaterThan(100));
      // The reader looks back; the page leaves them alone for a while.
      await tester.drag(find.byType(ReadAlongText), const Offset(0, 90));
      await tester.pumpAndSettle();
      final looked = scroll.position.pixels;
      await tester.pumpWidget(along(82));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, looked);
      await tester.pumpWidget(along(95));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, isNot(looked));
    });

    testWidgets('ReflowText ends at the height of ordinary text', (
      tester,
    ) async {
      const words = 'one two three four five six seven eight nine ten';
      Widget at(double size, {bool plain = false}) => host(
        SizedBox(
          width: 200,
          child: plain
              ? Text(words, style: TextStyle(fontSize: size))
              : ReflowText(words, style: TextStyle(fontSize: size)),
        ),
      );
      await tester.pumpWidget(at(30, plain: true));
      final goal = tester.getSize(find.text(words)).height;
      await tester.pumpWidget(at(14));
      final small = tester.getSize(find.byType(ReflowText)).height;
      await tester.pumpWidget(at(30));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(find.byType(ReflowText)).height, closeTo(small, 2));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(ReflowText)).height,
        closeTo(goal, 0.5),
      );
    });

    testWidgets('ChapterScrubber names chapters by their real length', (
      tester,
    ) async {
      final ended = <double>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 400,
            child: Holder<double>(
              0,
              (p, set) => ChapterScrubber(
                chapters: const [
                  ChapterSpan('Long', 9),
                  ChapterSpan('Short', 1),
                ],
                position: p,
                onChanged: set,
                onChangeEnd: ended.add,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Long'), findsOneWidget);
      final bar = tester.getRect(find.byType(ChapterScrubber));
      await tester.dragFrom(
        bar.bottomLeft + const Offset(4, -20),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Long'), findsOneWidget);
      await tester.dragFrom(
        bar.bottomLeft + const Offset(4, -20),
        const Offset(380, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Short'), findsOneWidget);
      expect(ended.last, closeTo(0.96, 0.02));
    });
  });

  group('callbacks', () {
    // Under reduced motion everything finishes at once, which used to call
    // back in the middle of the parent's build.
    final cases = <String, Widget Function(bool on, VoidCallback done)>{
      'TransferFlow': (on, done) => TransferFlow(
        phase: on ? TransferPhase.success : TransferPhase.sending,
        from: const SizedBox(),
        to: const SizedBox(),
        onResolved: done,
      ),
      'SpringBuilder': (on, done) => SpringBuilder(
        value: on ? 1 : 0,
        onSettled: done,
        builder: (context, v, _) => const SizedBox(),
      ),
      'BookOpen': (on, done) => BookOpen(
        open: on,
        onOpened: done,
        cover: const SizedBox(),
        page: const SizedBox(),
      ),
      'FolderDrop': (on, done) =>
          FolderDrop(items: [if (on) const SizedBox()], onReceived: done),
      'BookTower': (on, done) => BookTower(
        books: [if (on) const TowerBook('one', Colors.teal)],
        onLanded: done,
      ),
      'StampCard': (on, done) =>
          StampCard(slots: 1, stamped: on ? 1 : 0, onComplete: done),
      'PressReveal': (on, done) => PressReveal(
        progress: on ? 1 : 0,
        onDone: done,
        draft: const SizedBox(width: 50, height: 50),
        finished: const SizedBox(),
      ),
      'ReceiptPrint': (on, done) => ReceiptPrint(
        printed: on,
        title: 'Thanks',
        lines: const [],
        onPrinted: done,
      ),
      'MembershipCard': (on, done) => MembershipCard(
        active: on,
        title: 'a',
        status: 'b',
        onActivated: done,
      ),
      'PlaneSend': (on, done) =>
          PlaneSend(sent: on, onGone: done, child: const SizedBox()),
      'InkReveal': (on, done) =>
          InkReveal(visible: on, onRevealed: done, child: const SizedBox()),
      'LetterUnfold': (on, done) =>
          LetterUnfold(open: on, onOpened: done, child: const SizedBox()),
      'Flourish': (on, done) => Flourish(visible: on, onDrawn: done),
    };
    for (final MapEntry(key: name, value: build) in cases.entries) {
      testWidgets('$name may set state when it finishes in reduced motion', (
        tester,
      ) async {
        var done = 0;
        var on = false;
        late StateSetter set;
        await tester.pumpWidget(
          reduced(
            host(
              StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return build(on, () => setState(() => done++));
                },
              ),
            ),
          ),
        );
        set(() => on = true);
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(done, 1);
      });
    }
  });

  testWidgets('every run is reported in reduced motion, not only the first', (
    tester,
  ) async {
    var landed = 0;
    for (var n = 0; n < 4; n++) {
      await tester.pumpWidget(
        reduced(
          host(
            BookTower(
              onLanded: () => landed++,
              books: [
                for (var i = 0; i < n; i++) const TowerBook('b', Colors.teal),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }
    expect(landed, 3);
  });

  group('discovery', () {
    testWidgets('TopicBubbles never leaves bubbles overlapping', (
      tester,
    ) async {
      final topics = [
        for (var i = 0; i < 9; i++) Topic('t$i', Colors.primaries[i]),
      ];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 360,
            child: Holder<Set<int>>(
              const {},
              (on, set) => TopicBubbles(
                topics: topics,
                selected: on,
                onToggle: (i) => set({...on, i}),
              ),
            ),
          ),
        ),
      );
      final before = tester.getSize(
        find
            .ancestor(of: find.text('t0'), matching: find.byType(CustomPaint))
            .first,
      );
      await tester.tap(find.text('t0'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('t5'));
      await tester.pumpAndSettle();
      final rects = [
        for (var i = 0; i < 9; i++)
          tester.getRect(
            find
                .ancestor(
                  of: find.text('t$i'),
                  matching: find.byType(CustomPaint),
                )
                .first,
          ),
      ];
      expect(rects[0].width, greaterThan(before.width * 1.2));
      for (var i = 0; i < 9; i++) {
        for (var j = i + 1; j < 9; j++) {
          expect(
            (rects[i].center - rects[j].center).distance,
            greaterThan((rects[i].width + rects[j].width) / 2 - 2),
            reason: '$i and $j',
          );
        }
      }
    });

    testWidgets('FilterGrid drops hidden items and brings them back in place', (
      tester,
    ) async {
      Widget grid(List<int> shown) => host(
        SizedBox(
          width: 300,
          height: 400,
          child: ListView(
            children: [
              FilterGrid(
                itemCount: 4,
                shown: shown,
                columns: 2,
                aspectRatio: 2,
                gap: 0,
                itemBuilder: (context, i) => Text('item $i'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(grid([0, 1, 2, 3]));
      final first = tester.getTopLeft(find.text('item 0'));
      await tester.pumpWidget(grid([3]));
      await tester.pump(_still);
      expect(find.text('item 0'), findsOneWidget, reason: 'still leaving');
      await tester.pumpAndSettle();
      expect(find.text('item 0'), findsNothing);
      expect(tester.getTopLeft(find.text('item 3')), first);
      // Interrupted halfway, it changes its mind without being rebuilt.
      await tester.pumpWidget(grid([]));
      await tester.pump(_still);
      await tester.pumpWidget(grid([3]));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('item 3')), first);
      await tester.pumpWidget(grid([0, 1, 2, 3]));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('item 0')), first);
    });
  });

  group('writing', () {
    testWidgets('FormatBar swaps switches for styles and reports both', (
      tester,
    ) async {
      final toggled = <int>[];
      int? style;
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (open, set) => FormatBar(
              tools: const [
                FormatTool(Icons.format_bold, 'Bold'),
                FormatTool(Icons.format_italic, 'Italic'),
              ],
              active: const {0},
              onToggle: toggled.add,
              styles: const ['Body', 'Title'],
              style: 0,
              onStyle: (i) => style = i,
              stylesOpen: open,
              onStylesOpen: set,
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.format_italic));
      expect(toggled, [1]);
      expect(find.text('Title'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Paragraph style, Body'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.format_bold), findsNothing);
      await tester.tap(find.text('Title'));
      expect(style, 1);
    });

    testWidgets('SaveIndicator turns only while saving and offers a retry', (
      tester,
    ) async {
      var retries = 0;
      Widget at(SaveState s) =>
          host(SaveIndicator(state: s, onRetry: () => retries++));
      await tester.pumpWidget(at(SaveState.saving));
      await tester.pump(const Duration(seconds: 5));
      expect(tester.hasRunningAnimations, isTrue);
      expect(find.text('Saved'), findsNothing, reason: 'never claims success');
      expect(find.text('Try again'), findsNothing);
      await tester.pumpWidget(at(SaveState.failed));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      expect(retries, 1);
      await tester.pumpWidget(at(SaveState.saved));
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('CorrectableText lets an issue be reviewed without aiming', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      TextIssue? seen;
      Widget at(String text, List<TextIssue> issues) => host(
        CorrectableText(
          text: text,
          issues: issues,
          onIssueTap: (i) => seen = i,
        ),
      );
      const issue = TextIssue(2, 10);
      await tester.pumpWidget(at('A seperate room', const [issue]));
      tester.semantics.customAction(
        find.semantics.byLabel('A seperate room'),
        const CustomSemanticsAction(label: 'Review “seperate”'),
      );
      expect(seen, issue);
      await tester.pumpWidget(at('A separate room', const []));
      await tester.pump(_still);
      // A second correction before the first has settled.
      await tester.pumpWidget(at('A very separate room', const []));
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('A very separate room'), findsOne);
      await tester.pumpWidget(at('', const []));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('CharacterBudget counts only when room runs short', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Widget at(int used) =>
          host(CharacterBudget(used: used, limit: 100, warnAt: 10));
      double shown() =>
          tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
      await tester.pumpWidget(at(50));
      expect(shown(), 0);
      await tester.pumpWidget(at(95));
      await tester.pumpAndSettle();
      expect(shown(), 1);
      expect(find.text('5'), findsOneWidget);
      await tester.pumpWidget(at(103));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('3 characters over the limit'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('FocusParagraphs brings the current one to its anchor', (
      tester,
    ) async {
      final paragraphs = [for (var i = 0; i < 20; i++) 'paragraph $i'];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (at, set) => FocusParagraphs(
              paragraphs: paragraphs,
              current: at,
              onFocus: set,
              height: 300,
              anchor: 0.5,
            ),
          ),
        ),
      );
      await tester.tap(find.text('paragraph 4'));
      await tester.pumpAndSettle();
      final window = tester.getRect(find.byType(FocusParagraphs));
      expect(
        tester.getCenter(find.text('paragraph 4')).dy,
        closeTo(window.center.dy, 30),
      );
      double ink(int i) =>
          tester.widget<Text>(find.text('paragraph $i')).style!.color!.a;
      expect(ink(4), closeTo(1, 0.01));
      expect(ink(5), greaterThan(ink(6)));
      await tester.tap(find.text('paragraph 4'));
      await tester.pumpAndSettle();
      expect(ink(6), closeTo(1, 0.01));
    });
  });

  testWidgets('FocusParagraphs leaves the page around it alone', (
    tester,
  ) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    Widget at(int? i) => MaterialApp(
      home: Scaffold(
        body: ListView(
          controller: page,
          children: [
            const SizedBox(height: 250),
            FocusParagraphs(
              paragraphs: [for (var i = 0; i < 20; i++) 'paragraph $i'],
              current: i,
              onFocus: (_) {},
              height: 300,
            ),
            const SizedBox(height: 900),
          ],
        ),
      ),
    );
    await tester.pumpWidget(at(null));
    await tester.pumpWidget(at(5));
    await tester.pumpAndSettle();
    expect(page.offset, 0);
    final window = tester.getRect(find.byType(FocusParagraphs));
    expect(window.contains(tester.getCenter(find.text('paragraph 5'))), isTrue);
  });

  group('collections', () {
    testWidgets('RibbonBookmark toggles, survives rapid taps and rests', (
      tester,
    ) async {
      final states = <bool>[];
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (on, set) => RibbonBookmark(
              marked: on,
              onChanged: (v) {
                states.add(v);
                set(v);
              },
              child: const SizedBox(width: 200, height: 300),
            ),
          ),
        ),
      );
      final corner = find.bySemanticsLabel('Bookmark this page');
      for (var i = 0; i < 3; i++) {
        await tester.tap(corner);
        await tester.pump(_still);
      }
      expect(states, [true, false, true]);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('CoverFan covers can be picked only while open', (
      tester,
    ) async {
      int? picked;
      var taps = 0;
      Widget fan(bool open) => host(
        CoverFan(
          open: open,
          onTap: () => taps++,
          onCoverTap: (i) => picked = i,
          covers: [
            for (var i = 0; i < 3; i++) ColoredBox(color: Colors.primaries[i]),
          ],
        ),
      );
      await tester.pumpWidget(fan(false));
      await tester.tap(find.byType(CoverFan));
      expect((taps, picked), (1, null));
      await tester.pumpWidget(fan(true));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CoverFan));
      expect(taps, 1);
      expect(picked, isNotNull);
    });

    testWidgets('FolderDrop reports landings and keeps what is taken out', (
      tester,
    ) async {
      var landed = 0;
      Widget folder(int n) => host(
        FolderDrop(
          onReceived: () => landed++,
          items: [for (var i = 0; i < n; i++) Text('item $i')],
        ),
      );
      await tester.pumpWidget(folder(0));
      await tester.pumpWidget(folder(1));
      await tester.pump(_still);
      expect(landed, 0);
      await tester.pumpAndSettle();
      expect(landed, 1);
      await tester.pumpWidget(folder(0));
      await tester.pump(_still);
      expect(find.text('item 0'), findsOneWidget, reason: 'still leaving');
      await tester.pumpAndSettle();
      expect(find.text('item 0'), findsNothing);
      expect(landed, 1);
    });

    testWidgets('BookShelf turns one book out and puts it back', (
      tester,
    ) async {
      final picks = <int?>[];
      await tester.pumpWidget(
        host(
          Holder<int?>(
            null,
            (book, set) => BookShelf(
              selected: book,
              onSelected: (i) {
                picks.add(i);
                set(i);
              },
              books: [
                for (var i = 0; i < 3; i++)
                  ShelfBook(
                    title: 'b$i',
                    color: Colors.brown,
                    cover: Text('cover $i'),
                  ),
              ],
            ),
          ),
        ),
      );
      final before = tester.getTopLeft(find.text('b2')).dx;
      await tester.tap(find.text('b0'));
      await tester.pumpAndSettle();
      expect(find.text('cover 0'), findsOneWidget);
      expect(find.text('b0'), findsNothing);
      expect(tester.getTopLeft(find.text('b2')).dx, greaterThan(before + 50));
      await tester.tap(find.text('cover 0'));
      await tester.pumpAndSettle();
      expect(picks, [0, null]);
      expect(find.text('cover 0'), findsNothing);
    });
  });

  group('community', () {
    testWidgets('ReplyThread builds replies only once opened', (tester) async {
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (open, set) => ReplyThread(
              root: const Text('root'),
              replies: const [Text('first'), Text('second')],
              open: open,
              onOpenChanged: set,
            ),
          ),
        ),
      );
      expect(find.text('first'), findsNothing);
      await tester.tap(find.text('2 replies'));
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
      await tester.tap(find.text('Hide replies'));
      await tester.pump(_still);
      await tester.tap(find.text('2 replies'));
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
    });

    testWidgets('MemberCircle seats people evenly and lets them leave', (
      tester,
    ) async {
      Widget circle(List<int> ids) => host(
        MemberCircle(
          members: [
            for (final i in ids)
              CircleMember(id: i, name: 'm$i', avatar: Text('$i')),
          ],
        ),
      );
      await tester.pumpWidget(circle([0, 1]));
      final middle = tester.getCenter(find.byType(MemberCircle));
      expect(tester.getCenter(find.text('1')).dy, greaterThan(middle.dy));
      await tester.pumpWidget(circle([0, 1, 2]));
      await tester.pump(_still);
      await tester.pumpWidget(circle([0, 2]));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsNothing);
      expect(tester.getCenter(find.text('2')).dy, greaterThan(middle.dy));
      // Back again before having quite gone.
      await tester.pumpWidget(circle([0]));
      await tester.pump(_still);
      await tester.pumpWidget(circle([0, 2]));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('StarRating gives halves by touch and by screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      double? last;
      await tester.pumpWidget(
        host(
          Holder<double>(
            0,
            (v, set) => StarRating(
              value: v,
              size: 40,
              gap: 10,
              onChanged: (n) {
                last = n;
                set(n);
              },
            ),
          ),
        ),
      );
      final left = tester.getRect(find.byType(StarRating)).centerLeft;
      await tester.tapAt(left + const Offset(110, 0));
      expect(last, 2.5);
      await tester.pumpAndSettle();
      tester.semantics.increase(find.semantics.byValue('2.5 of 5'));
      expect(last, 3);
      await tester.dragFrom(left + const Offset(100, 0), const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(last, 0);
      await tester.pumpWidget(host(const StarRating(value: 4)));
      await tester.tap(find.byType(StarRating));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('PollBars hides shares until there is a vote', (tester) async {
      final handle = tester.ensureSemantics();
      int? vote;
      Widget poll(int? chosen) => host(
        PollBars(
          options: const ['yes', 'no'],
          votes: const [3, 1],
          chosen: chosen,
          onVote: (i) => vote = i,
        ),
      );
      await tester.pumpWidget(poll(null));
      expect(find.bySemanticsLabel('yes'), findsOneWidget);
      await tester.tap(find.text('no'));
      expect(vote, 1);
      await tester.pumpWidget(poll(1));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('yes, 75%'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      handle.dispose();
    });
  });

  group('achievements', () {
    testWidgets('StampCard prints at contact and reports a full card', (
      tester,
    ) async {
      var full = 0;
      Widget card(int n) =>
          host(StampCard(slots: 2, stamped: n, onComplete: () => full++));
      await tester.pumpWidget(card(0));
      await tester.pumpWidget(card(1));
      await tester.pump(_still);
      expect(find.text('1'), findsOneWidget, reason: 'not stamped yet');
      await tester.pumpAndSettle();
      expect(find.text('1'), findsNothing);
      expect(full, 0);
      await tester.pumpWidget(card(2));
      await tester.pumpAndSettle();
      expect(full, 1);
      await tester.pumpWidget(card(0));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
      expect(full, 1);
    });

    testWidgets('BookTower stays within its height however tall it grows', (
      tester,
    ) async {
      var landed = 0;
      Widget tower(int n) => host(
        BookTower(
          height: 200,
          onLanded: () => landed++,
          books: [for (var i = 0; i < n; i++) TowerBook('b$i', Colors.teal)],
        ),
      );
      await tester.pumpWidget(tower(1));
      await tester.pumpWidget(tower(20));
      await tester.pumpAndSettle();
      expect(landed, 1);
      final area = tester.getRect(find.byType(BookTower));
      expect(tester.getRect(find.text('b19')).top, greaterThan(area.top));
      await tester.pumpWidget(tower(0));
      await tester.pumpAndSettle();
      expect(landed, 1);
    });
  });

  group('publishing', () {
    testWidgets('PressReveal is done only when the work is', (tester) async {
      var done = 0;
      Widget press(double p) => host(
        PressReveal(
          progress: p,
          onDone: () => done++,
          draft: const SizedBox(width: 100, height: 100),
          finished: const Text('live'),
        ),
      );
      await tester.pumpWidget(press(0));
      await tester.pumpWidget(press(0.99));
      await tester.pumpAndSettle();
      expect(done, 0);
      expect(find.semantics.byLabel('live'), findsNothing);
      await tester.pumpWidget(press(1));
      await tester.pumpAndSettle();
      expect(done, 1);
      await tester.pumpWidget(reduced(press(0)));
      expect(done, 1);
    });

    testWidgets('UnlockText tells a screen reader no more than it shows', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Widget text(bool open) => host(
        UnlockText(
          text: 'free secret',
          free: 4,
          unlocked: open,
          gate: TextButton(onPressed: () {}, child: const Text('unlock')),
        ),
      );
      await tester.pumpWidget(text(false));
      expect(find.bySemanticsLabel(RegExp('secret')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^free … ')), findsOneWidget);
      await tester.pumpWidget(text(true));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('free secret'), findsOneWidget);
      expect(find.text('unlock'), findsNothing);
      await tester.pumpWidget(text(false));
      await tester.pumpAndSettle();
      expect(find.text('unlock'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('ReceiptPrint prints nothing until told to', (tester) async {
      var printed = 0;
      Widget receipt(bool on) => host(
        ReceiptPrint(
          printed: on,
          title: 'Thanks',
          lines: const [ReceiptLine('Total', '5.00')],
          onPrinted: () => printed++,
        ),
      );
      await tester.pumpWidget(receipt(false));
      await tester.pump(const Duration(seconds: 10));
      expect(printed, 0);
      expect(find.semantics.byLabel('Total'), findsNothing);
      final hidden = tester.getTopLeft(find.text('Total')).dy;
      await tester.pumpWidget(receipt(true));
      await tester.pumpAndSettle();
      expect(printed, 1);
      expect(
        tester.getTopLeft(find.text('Total')).dy,
        greaterThan(hidden + 50),
      );
    });

    testWidgets('MembershipCard reports activation, not cancellation', (
      tester,
    ) async {
      var active = 0;
      Widget card(bool on) => host(
        MembershipCard(
          active: on,
          title: 'Friend',
          status: on ? 'on' : 'off',
          onActivated: () => active++,
        ),
      );
      await tester.pumpWidget(card(false));
      await tester.pumpWidget(card(true));
      await tester.pump(_still);
      await tester.pumpWidget(card(false));
      await tester.pumpAndSettle();
      expect(active, 0);
      await tester.pumpWidget(card(true));
      await tester.pumpAndSettle();
      expect(active, 1);
    });
  });

  group('feedback', () {
    testWidgets('NoticeStack hides what is behind until opened', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (open, set) => NoticeStack(
              notices: const [Text('a'), Text('b'), Text('c'), Text('d')],
              open: open,
              onOpenChanged: set,
            ),
          ),
        ),
      );
      final closed = tester.getSize(find.byType(NoticeStack)).height;
      expect(find.semantics.byLabel('d'), findsNothing);
      await tester.tap(find.byType(NoticeStack));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(NoticeStack)).height,
        greaterThan(closed * 2),
      );
      expect(
        tester.getTopLeft(find.text('d')).dy,
        greaterThan(tester.getTopLeft(find.text('c')).dy + 50),
      );
    });

    testWidgets('ConnectionStrip stays while offline and leaves afterwards', (
      tester,
    ) async {
      var hidden = 0;
      Widget strip(bool online) =>
          host(ConnectionStrip(online: online, onHidden: () => hidden++));
      await tester.pumpWidget(strip(true));
      expect(tester.getSize(find.byType(ConnectionStrip)).height, 0);
      await tester.pumpWidget(strip(false));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('You’re offline'), findsOneWidget);
      // A flicker: back for a moment, then gone again.
      await tester.pumpWidget(strip(true));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpWidget(strip(false));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('You’re offline'), findsOneWidget);
      expect(hidden, 0);
      await tester.pumpWidget(strip(true));
      await tester.pumpAndSettle();
      expect(hidden, 1);
      expect(tester.getSize(find.byType(ConnectionStrip)).height, 0);
    });

    testWidgets('ConnectionStrip keeps its reading time in reduced motion', (
      tester,
    ) async {
      Widget strip(bool online) =>
          reduced(host(ConnectionStrip(online: online)));
      await tester.pumpWidget(strip(false));
      await tester.pumpWidget(strip(true));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Back online'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Back online'), findsNothing);
    });

    testWidgets('PlaneSend leaves only once sent and can start over', (
      tester,
    ) async {
      var gone = 0;
      Widget note(bool sent) => host(
        PlaneSend(
          sent: sent,
          onGone: () => gone++,
          after: const Text('sent'),
          child: const Text('note'),
        ),
      );
      await tester.pumpWidget(note(false));
      expect(find.text('sent'), findsNothing);
      await tester.pumpWidget(note(true));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(note(false));
      await tester.pumpAndSettle();
      expect(gone, 0);
      expect(find.text('note'), findsOneWidget);
      await tester.pumpWidget(note(true));
      await tester.pumpAndSettle();
      expect(gone, 1);
      expect(find.text('sent'), findsOneWidget);
      expect(find.text('note'), findsNothing);
    });
  });

  group('paper', () {
    testWidgets('InkReveal keeps hidden content out of reach', (tester) async {
      var taps = 0;
      var shown = 0;
      Widget ink(bool on) => host(
        InkReveal(
          visible: on,
          onRevealed: () => shown++,
          child: TextButton(onPressed: () => taps++, child: const Text('go')),
        ),
      );
      await tester.pumpWidget(ink(false));
      await tester.tap(find.text('go'), warnIfMissed: false);
      expect(taps, 0);
      await tester.pumpWidget(ink(true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('go'));
      expect((taps, shown), (1, 1));
    });

    testWidgets('WaxSeal can be broken while it is being made', (tester) async {
      final states = <bool>[];
      await tester.pumpWidget(
        host(
          Holder<bool>(
            false,
            (on, set) => WaxSeal(
              sealed: on,
              onChanged: (v) {
                states.add(v);
                set(v);
              },
            ),
          ),
        ),
      );
      expect(find.byType(Icon), findsNothing);
      await tester.tap(find.byType(WaxSeal));
      await tester.pump(_still);
      await tester.tap(find.byType(WaxSeal));
      await tester.pumpAndSettle();
      expect(find.byType(Icon), findsNothing);
      await tester.tap(find.byType(WaxSeal));
      await tester.pumpAndSettle();
      expect(find.byType(Icon), findsWidgets);
      expect(states, [true, false, true]);
    });

    testWidgets('LetterUnfold lies flat as the plain page', (tester) async {
      var opened = 0;
      Widget letter(bool open) => host(
        LetterUnfold(
          open: open,
          onOpened: () => opened++,
          child: const Text('Dear'),
        ),
      );
      await tester.pumpWidget(letter(false));
      expect(find.semantics.byLabel('Dear'), findsNothing);
      await tester.pumpWidget(letter(true));
      await tester.pumpAndSettle();
      expect(find.text('Dear'), findsOneWidget);
      expect(opened, 1);
      await tester.pumpWidget(letter(false));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('Flourish draws every style at once in reduced motion', (
      tester,
    ) async {
      for (final style in FlourishStyle.values) {
        var drawn = 0;
        Widget ornament(bool on) => reduced(
          host(
            Flourish(
              key: ValueKey(style),
              visible: on,
              style: style,
              onDrawn: () => drawn++,
            ),
          ),
        );
        await tester.pumpWidget(ornament(false));
        await tester.pumpWidget(ornament(true));
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse);
        expect(drawn, 1);
      }
    });
  });
}
