// Drives the real app on a device or simulator.
//
//   flutter test integration_test -d <device>
//   flutter test integration_test -d <device> --dart-define=ONLY=page-curl
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motion_studio_showcase/app/theme.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/main.dart';
import 'package:motion_studio_showcase/screens/detail_screen.dart';
import 'package:motion_studio_showcase/screens/home_screen.dart';

const _only = String.fromEnvironment('ONLY');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive
    // Demos send their own touches, which the binding would otherwise print and
    // drop: every demo would "play" without anything reacting.
    ..shouldPropagateDevicePointerEvents = true;

  Future<void> wait(WidgetTester tester, int ms) =>
      tester.pump(Duration(milliseconds: ms));

  testWidgets('find a component, watch it and come back', (tester) async {
    await tester.pumpWidget(const MotionStudioApp());
    await wait(tester, 1200);
    await tester.enterText(find.byType(TextField).first, 'like button');
    await wait(tester, 600);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -420),
    );
    await wait(tester, 900);
    await tester.tap(find.byType(EntryCard).first);
    await wait(tester, 1800);
    expect(find.byType(DetailScreen), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to library'));
    await wait(tester, 1200);
    expect(find.byType(DetailScreen), findsNothing);
  });

  testWidgets('scripted touches reach the components', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: showcaseTheme(Brightness.light),
        home: DetailScreen(
          entry: catalog.firstWhere((e) => e.id == 'star-rating'),
        ),
      ),
    );
    expect(find.text('How was it?'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      if (find.text('How was it?').evaluate().isEmpty) break;
      await wait(tester, 200);
    }
    expect(find.text('How was it?'), findsNothing);
  });

  testWidgets(
    'every component plays its demo to the end',
    (tester) async {
      for (final entry in catalog) {
        if (_only.isNotEmpty && entry.id != _only) continue;
        debugPrint('playing ${entry.id}');
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(entry.id),
            theme: showcaseTheme(Brightness.light),
            home: DetailScreen(entry: entry),
          ),
        );
        await wait(tester, 1300);
        expect(find.byTooltip('Pause'), findsOneWidget, reason: entry.id);
        for (var i = 0; i < 60; i++) {
          if (find.byTooltip('Play demo').evaluate().isNotEmpty) break;
          await wait(tester, 300);
        }
        expect(find.byTooltip('Play demo'), findsOneWidget, reason: entry.id);
        expect(tester.takeException(), isNull, reason: entry.id);
      }
    },
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
