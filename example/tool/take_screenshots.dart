// Renders the showcase app itself, headless, for the README and for review.
//
//   flutter test tool/take_screenshots.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_studio_showcase/main.dart';
import 'package:motion_studio_showcase/screens/home_screen.dart';

import 'harness.dart';

const _desktop = Size(1280, 860);
const _tablet = Size(834, 1112);
const _phone = Size(393, 852);

void main() {
  final out = Directory(env('OUT', '../docs/assets/screenshots'));
  final only = env('ONLY');
  setUpAll(prepare);

  void shoot(
    String name,
    Size size, {
    ThemeMode mode = ThemeMode.light,
    Future<void> Function(WidgetTester tester)? before,
  }) {
    if (only.isNotEmpty && !name.contains(only)) return;
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..padding = size == _phone
            ? const FakeViewPadding(top: 54, bottom: 24)
            : FakeViewPadding.zero;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      try {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MotionStudioApp(initialMode: mode),
          ),
        );
        for (var i = 0; i < 90; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await before?.call(tester);
        // Pictures read back from the engine arrive outside the test's clock.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          out.createSync(recursive: true);
          File(
            '${out.path}/$name.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> scroll(WidgetTester tester, double by) async {
    await tester.drag(
      find.byType(CustomScrollView).first,
      Offset(0, -by),
      warnIfMissed: false,
    );
    await run(tester, 1600);
  }

  Future<void> open(WidgetTester tester, String query, int playFor) async {
    await tester.enterText(find.byType(TextField).first, query);
    await run(tester, 400);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -420),
    );
    await run(tester, 800);
    await tester.tap(find.byType(EntryCard).first);
    await run(tester, playFor);
  }

  shoot('home-light', _desktop);
  shoot('home-dark', _desktop, mode: ThemeMode.dark);
  shoot('library-light', _desktop, before: (t) => scroll(t, 470));
  shoot(
    'library-dark',
    _desktop,
    mode: ThemeMode.dark,
    before: (t) => scroll(t, 1500),
  );
  shoot('detail-light', _desktop, before: (t) => open(t, 'balloon', 1900));
  shoot(
    'detail-dark',
    _desktop,
    mode: ThemeMode.dark,
    before: (t) => open(t, 'confetti', 2150),
  );
  shoot(
    'tablet-detail',
    _tablet,
    mode: ThemeMode.dark,
    before: (t) => open(t, 'read along', 2600),
  );
  shoot('phone-home', _phone);
  shoot('phone-library', _phone, before: (t) => scroll(t, 620));
  Future<void> browse(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Browse categories'));
    await run(tester, 900);
  }

  shoot('categories', _tablet, before: browse);
  shoot('phone-categories', _phone, before: browse);
  shoot('phone-detail', _phone, before: (t) => open(t, 'like button', 1700));
  shoot(
    'phone-code',
    _phone,
    mode: ThemeMode.dark,
    before: (t) async {
      await open(t, 'flip', 1500);
      await t.drag(find.text('Tune it'), const Offset(0, -330));
      await run(t, 1400);
    },
  );
  shoot(
    'phone-empty',
    _phone,
    before: (t) async {
      await t.enterText(find.byType(TextField).first, 'zeppelin');
      await run(t, 300);
      await scroll(t, 420);
      await run(t, 1200);
    },
  );

  Future<void> art(WidgetTester tester) async {
    await tester.tap(find.text('Motion graphics').first);
    await run(tester, 500);
    await scroll(tester, 470);
  }

  Future<void> immerse(WidgetTester tester, String query, int playFor) async {
    await open(tester, query, 900);
    await tester.ensureVisible(find.byTooltip('Full screen'));
    await run(tester, 200);
    await tester.tap(find.byTooltip('Full screen'));
    await run(tester, playFor);
  }

  shoot('art-library', _desktop, mode: ThemeMode.dark, before: art);
  shoot('phone-art', _phone, before: art);
  shoot(
    'phone-full-screen',
    _phone,
    before: (t) => immerse(t, 'deep field', 8600),
  );
  shoot(
    'phone-full-screen-tuning',
    _phone,
    before: (t) async {
      await immerse(t, 'daybreak', 5200);
      await t.tapAt(const Offset(200, 300));
      await run(t, 300);
      await t.tap(find.byTooltip('Tune it').last);
      await run(t, 400);
    },
  );
  shoot(
    'tablet-full-screen',
    _tablet,
    before: (t) => immerse(t, 'planet dance', 9500),
  );
}
