// What each component promises to the app that uses it, beyond how it looks.
// The showcase's test suite covers the visual matrix for every component.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

void main() {
  group('authentication', () {
    testWidgets('AuthModeMorph keeps typed text across modes', (tester) async {
      await tester.pumpWidget(
        host(
          Holder(
            AuthMode.signIn,
            (mode, set) => AuthModeMorph(
              mode: mode,
              onModeChanged: set,
              sharedFields: const [TextField(key: ValueKey('email'))],
              signUpLeading: const [TextField(key: ValueKey('name'))],
            ),
          ),
        ),
      );
      await tester.enterText(find.byKey(const ValueKey('email')), 'a@b.c');
      await tester.tap(find.text('Create account').first);
      await tester.pumpAndSettle();
      expect(find.text('a@b.c'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('name')), 'Mira');
      await tester.tap(find.text('Sign in').first);
      await tester.pumpAndSettle();
      expect(find.text('a@b.c'), findsOneWidget);
    });

    testWidgets('OtpInput takes digits only and completes once', (
      tester,
    ) async {
      final codes = <String>[];
      await tester.pumpWidget(
        host(OtpInput(length: 4, onCompleted: codes.add)),
      );
      await tester.enterText(find.byType(EditableText), '12');
      await tester.pump(const Duration(milliseconds: 400));
      expect(codes, isEmpty);
      await tester.enterText(find.byType(EditableText), '1a2b34');
      await tester.pump(const Duration(milliseconds: 400));
      expect(codes, ['1234']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('PasswordRevealField is secure at rest', (tester) async {
      bool obscured() =>
          tester.widget<EditableText>(find.byType(EditableText)).obscureText;
      await tester.pumpWidget(host(const PasswordRevealField()));
      expect(obscured(), isTrue);
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(obscured(), isFalse);
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(obscured(), isTrue);
    });

    testWidgets('ValidationFeedback shakes again on every attempt', (
      tester,
    ) async {
      Widget form(int attempt) => host(
        ValidationFeedback(
          status: ValidationStatus.error,
          message: 'Nope',
          attempt: attempt,
          child: const SizedBox(width: 200, height: 48, key: ValueKey('field')),
        ),
      );
      double x() => tester.getTopLeft(find.byKey(const ValueKey('field'))).dx;
      await tester.pumpWidget(form(1));
      await tester.pumpAndSettle();
      final rest = x();
      for (final attempt in const [2, 3]) {
        await tester.pumpWidget(form(attempt));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(x(), isNot(moreOrLessEquals(rest, epsilon: 0.5)));
        await tester.pumpAndSettle();
        expect(x(), moreOrLessEquals(rest));
      }
    });

    testWidgets('VerificationIndicator reports when it has resolved', (
      tester,
    ) async {
      var resolved = 0;
      Widget indicator(VerificationPhase phase) => host(
        VerificationIndicator(phase: phase, onResolved: () => resolved++),
      );
      await tester.pumpWidget(indicator(VerificationPhase.loading));
      await tester.pump(const Duration(seconds: 2));
      expect(resolved, 0);
      await tester.pumpWidget(indicator(VerificationPhase.success));
      await tester.pumpAndSettle();
      expect(resolved, 1);
    });

    testWidgets('OnboardingPager finishes from the last page', (tester) async {
      var finished = false;
      await tester.pumpWidget(
        host(
          OnboardingPager(
            onFinished: () => finished = true,
            steps: const [
              OnboardingStep(
                title: 'One',
                body: 'a',
                color: Colors.amber,
                layers: [],
              ),
              OnboardingStep(
                title: 'Two',
                body: 'b',
                color: Colors.teal,
                layers: [],
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(finished, isFalse);
      await tester.tap(find.text('Get started'));
      expect(finished, isTrue);
      await tester.pumpAndSettle();
    });
  });

  group('profile', () {
    testWidgets('SwipeDeck reports direction and springs back', (tester) async {
      final swipes = <(int, bool)>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 300,
            height: 400,
            child: SwipeDeck(
              itemCount: 3,
              onSwiped: (i, accepted) => swipes.add((i, accepted)),
              itemBuilder: (_, i) => ColoredBox(
                color: Colors.primaries[i],
                child: Text('card $i'),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.text('card 0'), const Offset(30, 0));
      await tester.pumpAndSettle();
      expect(swipes, isEmpty);
      await tester.drag(find.text('card 0'), const Offset(260, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.text('card 1'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(swipes, [(0, true), (1, false)]);
    });

    testWidgets('ExpandableAvatar opens, and closes when thrown', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const ExpandableAvatar(
            caption: Text('Ines'),
            child: ColoredBox(color: Colors.pink),
          ),
        ),
      );
      await tester.tap(find.byType(ExpandableAvatar));
      await tester.pumpAndSettle();
      expect(find.text('Ines'), findsOneWidget);
      await tester.dragFrom(const Offset(400, 260), const Offset(0, 220));
      await tester.pumpAndSettle();
      expect(find.text('Ines'), findsNothing);
    });

    testWidgets('ReadMoreText keeps the full text readable to semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final text = 'word ' * 60;
      await tester.pumpWidget(
        host(SizedBox(width: 240, child: ReadMoreText(text))),
      );
      expect(find.bySemanticsLabel(RegExp('^(word ?){60}')), findsOneWidget);
      final closed = tester.getSize(find.byType(ReadMoreText)).height;
      await tester.tap(find.text('Read more'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(ReadMoreText)).height,
        greaterThan(closed * 2),
      );
      semantics.dispose();
    });
  });

  group('navigation', () {
    testWidgets('PerspectiveDrawer follows a drag and commits', (tester) async {
      var open = false;
      await tester.pumpWidget(
        host(
          Holder(
            false,
            (value, set) => PerspectiveDrawer(
              isOpen: value,
              onChanged: (v) {
                open = v;
                set(v);
              },
              menuItems: const [Text('Menu')],
              child: const ColoredBox(color: Colors.white),
            ),
          ),
        ),
      );
      await tester.dragFrom(const Offset(4, 300), const Offset(500, 0));
      await tester.pumpAndSettle();
      expect(open, isTrue);
      await tester.tapAt(const Offset(700, 300));
      await tester.pumpAndSettle();
      expect(open, isFalse);
    });

    testWidgets('DragDismissRoute returns below and pops past the threshold', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const Text('home')),
      );
      unawaited(
        navigator.currentState!.push(
          DragDismissRoute<void>(
            builder: (_) => const Scaffold(body: Center(child: Text('page'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.timedDrag(
        find.text('page'),
        const Offset(0, 90),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      await tester.timedDrag(
        find.text('page'),
        const Offset(0, 260),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('routes return their result', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const SizedBox()),
      );
      Widget page(BuildContext context) => const Scaffold();
      for (final route in [
        SharedAxisRoute<int>(builder: page, axis: SharedAxis.depth),
        CircularRevealRoute<int>(builder: page, origin: const Offset(9, 9)),
        DragDismissRoute<int>(builder: page),
      ]) {
        final result = navigator.currentState!.push(route);
        await tester.pumpAndSettle();
        navigator.currentState!.pop(42);
        await tester.pumpAndSettle();
        expect(await result, 42);
      }
    });

    testWidgets('RadialMenu closes before running an action', (tester) async {
      var ran = 0;
      await tester.pumpWidget(
        host(
          RadialMenu(
            actions: [
              RadialAction(
                icon: Icons.edit,
                label: 'Write',
                onPressed: () => ran++,
              ),
              RadialAction(icon: Icons.mic, label: 'Record', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();
      expect(ran, 1);
    });
  });

  group('settings', () {
    testWidgets('StretchToggle is a semantic switch', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          Holder(
            false,
            (v, set) =>
                StretchToggle(value: v, onChanged: set, semanticLabel: 'Sound'),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Sound')),
        isSemantics(hasToggledState: true, isToggled: false),
      );
      await tester.tap(find.byType(StretchToggle));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Sound')),
        isSemantics(hasToggledState: true, isToggled: true),
      );
      semantics.dispose();
    });

    testWidgets('BalloonSlider clamps to its range', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 300,
            child: Holder(
              50.0,
              (v, set) => BalloonSlider(
                value: v,
                onChanged: (next) {
                  values.add(next);
                  set(next);
                },
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(BalloonSlider), const Offset(900, 0));
      expect(values.last, 100);
      await tester.drag(find.byType(BalloonSlider), const Offset(-900, 0));
      expect(values.last, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('UnfoldDropdown selects, and closes on an outside tap', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        host(
          Holder<String?>(
            'A',
            (v, set) => UnfoldDropdown<String>(
              items: const ['A', 'B', 'C'],
              value: v,
              labelOf: (s) => s,
              onChanged: (s) {
                picked = s;
                set(s);
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B').last);
      await tester.pumpAndSettle();
      expect(picked, 'B');
      await tester.tap(find.text('B'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('C'), findsNothing);
    });

    testWidgets('SuccessTakeover completes on show, not on hide', (
      tester,
    ) async {
      var completed = 0;
      Widget page({required bool visible}) => host(
        SuccessTakeover(
          completed: visible,
          title: 'Done',
          onCompleted: () => completed++,
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpWidget(page(visible: false));
      await tester.pumpWidget(page(visible: true));
      await tester.pumpAndSettle();
      expect(completed, 1);
      await tester.pumpWidget(page(visible: false));
      await tester.pumpAndSettle();
      expect(completed, 1);
      expect(find.text('Done'), findsNothing);
    });

    testWidgets('dialog and sheet return results', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        host(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      final dialog = showSpringDialog<int>(
        context: context,
        builder: (c) => TextButton(
          onPressed: () => Navigator.pop(c, 1),
          child: const Text('one'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();
      expect(await dialog, 1);

      final sheet = showElasticSheet<int>(
        context: context,
        builder: (c) => TextButton(
          onPressed: () => Navigator.pop(c, 2),
          child: const Text('two'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('two'));
      await tester.pumpAndSettle();
      expect(await sheet, 2);
    });

    testWidgets('ToastStack times out and runs actions', (tester) async {
      var undone = false;
      late BuildContext context;
      await tester.pumpWidget(
        host(
          ToastStack(
            child: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      ToastStack.of(context).show(const ToastData(message: 'gone soon'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('gone soon'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('gone soon'), findsNothing);

      ToastStack.of(context).show(
        ToastData(
          message: 'deleted',
          actionLabel: 'Undo',
          onAction: () => undone = true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(undone, isTrue);
    });
  });

  group('loading', () {
    testWidgets('SkeletonShimmer stops its ticker once loaded', (tester) async {
      Widget page({required bool loading}) => host(
        SkeletonShimmer(
          loading: loading,
          skeleton: const SkeletonBox(width: 100),
          child: const Text('ready'),
        ),
      );
      await tester.pumpWidget(page(loading: true));
      await tester.pump(const Duration(seconds: 3));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(page(loading: false));
      await tester.pumpAndSettle();
      expect(find.text('ready'), findsOneWidget);
    });

    testWidgets('LiquidRefresh refreshes once per pull', (tester) async {
      var refreshes = 0;
      await tester.pumpWidget(
        host(
          LiquidRefresh(
            onRefresh: () {
              refreshes++;
              return Future<void>.delayed(const Duration(seconds: 1));
            },
            child: ListView(children: const [Text('row')]),
          ),
        ),
      );
      await tester.drag(find.text('row'), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      await tester.timedDrag(
        find.text('row'),
        const Offset(0, 420),
        const Duration(milliseconds: 500),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(refreshes, 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    });
  });

  group('microinteractions', () {
    testWidgets('CopyButton writes to the clipboard and resets', (
      tester,
    ) async {
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      await tester.pumpWidget(host(const CopyButton(text: 'HERON')));
      await tester.tap(find.byType(CopyButton));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(clipboard, 'HERON');
      expect(find.text('Copied'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
    });

    testWidgets('HoldToConfirm needs the whole hold', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(
        host(
          HoldToConfirm(
            label: 'Delete',
            holdDuration: const Duration(seconds: 1),
            onConfirmed: () => confirmed++,
          ),
        ),
      );
      final center = tester.getCenter(find.byType(HoldToConfirm));
      var finger = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await finger.up();
      await tester.pumpAndSettle();
      expect(confirmed, 0);
      finger = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1100));
      await finger.up();
      expect(confirmed, 1);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('StatusButton ignores taps while loading', (tester) async {
      var presses = 0;
      Widget button(ButtonPhase phase) => host(
        StatusButton(phase: phase, label: 'Go', onPressed: () => presses++),
      );
      await tester.pumpWidget(button(ButtonPhase.loading));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byType(StatusButton), warnIfMissed: false);
      expect(presses, 0);
      await tester.pumpWidget(button(ButtonPhase.failure));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(StatusButton));
      expect(presses, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('SwipeActionTile only triggers past its threshold', (
      tester,
    ) async {
      var archived = 0;
      await tester.pumpWidget(
        host(
          SwipeActionTile(
            endAction: SwipeAction(
              icon: Icons.archive,
              label: 'Archive',
              color: Colors.teal,
              onTriggered: () => archived++,
            ),
            child: const SizedBox(height: 60, child: Text('row')),
          ),
        ),
      );
      Future<void> pull(double dx) async {
        await tester.timedDrag(
          find.byType(SwipeActionTile),
          Offset(dx, 0),
          const Duration(milliseconds: 500),
        );
        await tester.pumpAndSettle();
      }

      await pull(-50);
      await pull(160); // no start action
      expect(archived, 0);
      await pull(-180);
      expect(archived, 1);
    });
  });

  group('creative', () {
    testWidgets('FlipCard keeps the state of both faces', (tester) async {
      final flips = <bool>[];
      await tester.pumpWidget(
        host(
          FlipCard(
            onFlipped: flips.add,
            front: const SizedBox(
              width: 200,
              height: 120,
              child: Material(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: TextField(),
                ),
              ),
            ),
            back: const ColoredBox(color: Colors.indigo),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'still here');
      final card = tester.getRect(find.byType(FlipCard));
      await tester.dragFrom(
        card.bottomRight - const Offset(8, 8),
        const Offset(-170, 0),
      );
      await tester.pumpAndSettle();
      expect(flips, [false]);
      await tester.tapAt(card.center);
      await tester.pumpAndSettle();
      expect(flips, [false, true]);
      expect(find.text('still here'), findsOneWidget);
    });

    testWidgets('FlipCard only lets the visible face take taps', (
      tester,
    ) async {
      var front = 0;
      var back = 0;
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 200,
            height: 200,
            child: FlipCard(
              front: Center(
                child: TextButton(
                  onPressed: () => front++,
                  child: const Text('front'),
                ),
              ),
              back: Center(
                child: TextButton(
                  onPressed: () => back++,
                  child: const Text('back'),
                ),
              ),
            ),
          ),
        ),
      );
      final card = tester.getRect(find.byType(FlipCard));
      await tester.tapAt(card.center);
      await tester.pumpAndSettle();
      expect((front, back), (1, 0));
      await tester.tapAt(card.topLeft + const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tapAt(card.center);
      await tester.pumpAndSettle();
      expect((front, back), (1, 1));
    });

    testWidgets('ConfettiBurst paints nothing between bursts', (tester) async {
      final confetti = ConfettiController();
      addTearDown(confetti.dispose);
      await tester.pumpWidget(
        host(
          ConfettiBurst(
            controller: confetti,
            child: const SizedBox.square(dimension: 200),
          ),
        ),
      );
      expect(tester.hasRunningAnimations, isFalse);
      confetti.fire();
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('TextReveal exposes the whole sentence at once', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(host(const TextReveal('Hello out there')));
      expect(find.bySemanticsLabel('Hello out there'), findsOneWidget);
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    testWidgets('LiquidSwipe loops through its pages', (tester) async {
      final pages = <int>[];
      await tester.pumpWidget(
        host(
          LiquidSwipe(
            onPageChanged: pages.add,
            pages: const [
              ColoredBox(color: Colors.red),
              ColoredBox(color: Colors.blue),
            ],
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        await tester.dragFrom(const Offset(780, 300), const Offset(-600, 0));
        await tester.pumpAndSettle();
      }
      expect(pages, [1, 0]);
    });
  });
}
