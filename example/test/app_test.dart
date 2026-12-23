// The showcase app itself: finding a component, tuning it, playing it.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_studio_showcase/app/theme.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/main.dart';
import 'package:motion_studio_showcase/screens/detail_screen.dart';
import 'package:motion_studio_showcase/screens/home_screen.dart';
import 'package:motion_studio_showcase/screens/immersive_screen.dart';
import 'package:motion_studio_showcase/widgets/code_view.dart';
import 'package:motion_studio_showcase/widgets/theme_switch.dart';

import '../tool/harness.dart';

void main() {
  setUpAll(prepare);

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  void app(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    Size size = const Size(1280, 860),
    Widget home = const MotionStudioApp(initialMode: ThemeMode.light),
  }) => testWidgets(name, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    try {
      await tester.pumpWidget(home);
      await run(tester, 600);
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await run(tester, 6000);
      debugDefaultTargetPlatformOverride = null;
    }
    expect(timeDilation, 1, reason: 'the clock must be restored on leaving');
  });

  Widget detail(String id) => MaterialApp(
    home: DetailScreen(entry: catalog.firstWhere((e) => e.id == id)),
  );

  List<String> shown(WidgetTester tester) => [
    for (final card in tester.widgetList<EntryCard>(find.byType(EntryCard)))
      card.entry.id,
  ];

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).first, query);
    await run(tester, 300);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -400),
    );
    await run(tester, 600);
  }

  group('library', () {
    app('search ranks names first', (tester) async {
      await search(tester, 'like button');
      expect(shown(tester).first, 'like-button');
    });

    app('search finds components by Flutter API', (tester) async {
      await search(tester, 'custompainter');
      expect(shown(tester), isNotEmpty);
    });

    app('an empty result offers a way back', (tester) async {
      await search(tester, 'zeppelin');
      expect(find.text('No animation matches that'), findsOneWidget);
      await run(tester, 2500);
      await tester.ensureVisible(find.text('Clear filters'));
      await run(tester, 200);
      await tester.tap(find.text('Clear filters'));
      await run(tester, 600);
      expect(shown(tester), isNotEmpty);
    });

    app('category, complexity and technique combine', (tester) async {
      Future<void> choose(String label) async {
        await tester.tap(find.text(label).first);
        await run(tester, 400);
      }

      await choose('Navigation');
      await choose('Advanced');
      await choose('Explicit');
      final expected = [
        for (final e in catalog)
          if (e.category == MotionCategory.navigation &&
              e.complexity == Complexity.advanced &&
              e.technique == Technique.explicit)
            e.id,
      ];
      expect(expected, isNotEmpty);
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -400),
      );
      await run(tester, 600);
      expect(shown(tester), isNotEmpty);
      expect(expected, containsAll(shown(tester)));
    });

    app(
      'any category can be reached from the browse sheet',
      (tester) async {
        final last = categories.last;
        await tester.tap(find.byTooltip('Browse categories'));
        await run(tester, 700);
        await tester.ensureVisible(find.text(last.blurb));
        await run(tester, 100);
        await tester.tap(find.text(last.blurb));
        await run(tester, 900);
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -400),
        );
        await run(tester, 600);
        expect(shown(tester), isNotEmpty);
        for (final id in shown(tester)) {
          expect(catalog.firstWhere((e) => e.id == id).category, last);
        }
      },
      size: const Size(393, 852),
    );

    app('opens a preview and returns', (tester) async {
      await search(tester, 'flip');
      await tester.tap(find.byType(EntryCard).first);
      await run(tester, 900);
      expect(find.byType(DetailScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back to library'));
      await run(tester, 900);
      expect(find.byType(DetailScreen), findsNothing);
    });

    app('switches the theme everywhere', (tester) async {
      Brightness now() =>
          Theme.of(tester.element(find.byType(HomeScreen))).brightness;
      expect(now(), Brightness.light);
      await tester.tap(
        find.descendant(
          of: find.byType(ThemeSwitch),
          matching: find.byType(DayNightToggle),
        ),
      );
      await run(tester, 900);
      expect(now(), Brightness.dark);
    });
  });

  group('preview', () {
    app(
      'plays by itself, pauses, resumes and finishes',
      home: detail('like-button'),
      (tester) async {
        await run(tester, 400);
        expect(find.byTooltip('Pause'), findsOneWidget);
        await tester.tap(find.byTooltip('Pause'));
        await run(tester, 60);
        expect(find.byTooltip('Resume'), findsOneWidget);
        expect(timeDilation, greaterThan(1e6));
        await tester.tap(find.byTooltip('Resume'));
        await run(tester, 8000);
        expect(find.byTooltip('Play demo'), findsOneWidget);
      },
    );

    app('a touch on the stage takes over', home: detail('animated-toggle'), (
      tester,
    ) async {
      await run(tester, 200);
      expect(find.byTooltip('Pause'), findsOneWidget);
      await tester.tap(find.byType(StretchToggle).first);
      await run(tester, 200);
      expect(find.byTooltip('Play demo'), findsOneWidget);
    });

    app(
      'tuning rewrites the code sample; reset restores it',
      home: detail('like-button'),
      (tester) async {
        String code() => tester.widget<CodeView>(find.byType(CodeView)).code;
        final original = code();
        await tester.ensureVisible(find.byType(Slider).first);
        await run(tester, 100);
        await tester.drag(find.byType(Slider).first, const Offset(120, 0));
        await run(tester, 100);
        expect(code(), isNot(original));
        await tester.tap(find.byTooltip('Reset to defaults'));
        await run(tester, 200);
        expect(code(), original);
      },
    );

    app('copies the sample', home: detail('flip-card'), (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      final button = find.descendant(
        of: find.byType(CodeView),
        matching: find.byType(CopyButton),
      );
      await tester.ensureVisible(button);
      await run(tester, 100);
      await tester.tap(button);
      await run(tester, 300);
      expect(copied, contains('FlipCard('));
      expect(copied, contains("import 'package:flutter_motion_studio/"));
    });

    app('the Motion graphics filter shows art only', (tester) async {
      await tester.tap(find.text('Motion graphics').first);
      await run(tester, 600);
      final ids = shown(tester);
      expect(ids, isNotEmpty);
      for (final id in ids) {
        final entry = catalog.firstWhere((e) => e.id == id);
        expect(entry.category.isArt, isTrue, reason: id);
      }
    });

    for (final (name, size) in const [
      ('phone', Size(393, 852)),
      ('phone on its side', Size(852, 393)),
      ('tablet', Size(834, 1112)),
    ]) {
      app(
        'full screen on a $name: tune, pause, reset, leave',
        size: size,
        home: detail('light-painting'),
        (tester) async {
          await tester.ensureVisible(find.byTooltip('Full screen'));
          await run(tester, 200);
          await tester.tap(find.byTooltip('Full screen'));
          await run(tester, 900);
          expect(find.byType(ImmersiveScreen), findsOneWidget);
          expect(tester.getSize(find.byType(LightPainting).last), size);

          final bar = find.byTooltip('Leave full screen');
          double shown() => tester
              .widget<AnimatedOpacity>(
                find
                    .ancestor(of: bar, matching: find.byType(AnimatedOpacity))
                    .first,
              )
              .opacity;
          expect(shown(), 1);
          await run(tester, 4000);
          expect(shown(), 0, reason: 'controls step aside');
          await tester.tapAt(size.center(Offset.zero));
          await run(tester, 400);
          expect(shown(), 1, reason: 'a tap brings them back');

          final screen = find.byType(ImmersiveScreen);
          Finder inside(String tip) =>
              find.descendant(of: screen, matching: find.byTooltip(tip));
          await tester.tap(inside('Replay demo'));
          await run(tester, 600);
          await tester.tap(inside('Pause'));
          await run(tester, 100);
          expect(inside('Play'), findsOneWidget);
          await tester.tap(inside('Tune it'));
          await run(tester, 300);
          expect(
            find.descendant(of: screen, matching: find.byType(Slider)),
            findsWidgets,
          );
          await tester.tap(inside('Reset to defaults'));
          await run(tester, 300);
          await tester.tap(inside('Leave full screen'));
          await run(tester, 900);
          expect(screen, findsNothing);
          expect(find.byType(DetailScreen), findsOneWidget);
        },
      );
    }

    app(
      'every full-screen preview fits both ways up',
      size: const Size(393, 852),
      (tester) async {
        for (final entry in catalog.where((e) => e.immersive)) {
          for (final size in const [Size(393, 852), Size(852, 393)]) {
            tester.view.physicalSize = size;
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey((entry.id, size)),
                home: ImmersiveScreen(entry: entry),
              ),
            );
            await run(tester, 160);
            expect(tester.takeException(), isNull, reason: entry.id);
          }
        }
      },
    );

    for (final (name, size) in const [
      ('phone', Size(360, 740)),
      ('tablet', Size(820, 1180)),
      ('desktop', Size(1440, 900)),
    ]) {
      app('every preview fits on a $name', size: size, (tester) async {
        for (final entry in catalog) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(entry.id),
              theme: showcaseTheme(Brightness.light),
              home: DetailScreen(entry: entry),
            ),
          );
          await run(tester, 100);
          expect(tester.takeException(), isNull, reason: entry.id);
        }
      });
    }
  });
}
