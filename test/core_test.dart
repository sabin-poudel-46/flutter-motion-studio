import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

void main() {
  group('SpringCurve', () {
    test('starts at 0 and ends at 1 for any damping', () {
      for (final damping in const [0.2, 0.36, 0.5, 0.6, 0.8, 0.95]) {
        final curve = SpringCurve(damping: damping);
        expect(curve.transform(0), 0);
        expect(curve.transform(1), 1);
        expect(curve.transform(0.999), closeTo(1, 0.02), reason: '$damping');
      }
    });

    test('lower damping overshoots further', () {
      double peak(double damping) => [
        for (var t = 0.0; t < 1; t += 0.005)
          SpringCurve(damping: damping).transform(t),
      ].reduce((a, b) => a > b ? a : b);
      expect(peak(0.4), greaterThan(peak(0.7)));
      expect(peak(0.7), greaterThan(1));
    });
  });

  group('SpringBuilder', () {
    late double value;
    Widget spring(double target, {double? from, VoidCallback? onSettled}) =>
        host(
          SpringBuilder(
            value: target,
            from: from,
            onSettled: onSettled,
            builder: (context, v, _) {
              value = v;
              return const SizedBox();
            },
          ),
        );

    testWidgets('does not move on first build without from', (tester) async {
      await tester.pumpWidget(spring(5));
      expect(value, 5);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('settles exactly on the target', (tester) async {
      var settled = 0;
      await tester.pumpWidget(spring(1, from: 0, onSettled: () => settled++));
      expect(value, 0);
      await tester.pumpAndSettle();
      expect(value, 1);
      expect(settled, 1);
    });

    testWidgets('keeps its velocity when interrupted', (tester) async {
      await tester.pumpWidget(spring(0));
      await tester.pumpWidget(spring(100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final atInterruption = value;
      await tester.pumpWidget(spring(0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      // Still travelling the old way for a moment: no visible kink.
      expect(value, greaterThan(atInterruption));
      await tester.pumpAndSettle();
      expect(value, 0);
    });

    testWidgets('jumps under reduced motion', (tester) async {
      await tester.pumpWidget(reduced(spring(0)));
      await tester.pumpWidget(reduced(spring(100)));
      await tester.pump();
      expect(value, 100);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('Motion.drive ends dismissed at zero, completed at one', (
    tester,
  ) async {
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
    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(controller.dispose);
    Motion.drive(context, controller, 1);
    await tester.pumpAndSettle();
    expect(controller.status, AnimationStatus.completed);
    Motion.drive(context, controller, 0);
    await tester.pumpAndSettle();
    expect(controller.status, AnimationStatus.dismissed);
  });

  testWidgets('MotionSize accepts a zero duration', (tester) async {
    Widget box(double size) => host(
      MotionSize(
        duration: Duration.zero,
        child: SizedBox.square(dimension: size),
      ),
    );
    await tester.pumpWidget(box(20));
    await tester.pumpWidget(box(80));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(MotionSize)), const Size(80, 80));
  });

  testWidgets('ValuesBuilder turns round from where it is', (tester) async {
    late List<double> now;
    Widget app(List<double> values) => host(
      ValuesBuilder(
        values: values,
        curve: Curves.linear,
        duration: const Duration(milliseconds: 100),
        builder: (_, v) {
          now = v;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app([0, 10]));
    expect(now, [0, 10]);
    await tester.pumpWidget(app([10, 0]));
    await tester.pump(const Duration(milliseconds: 50));
    expect(now, [5, 5]);
    // A longer list: known values continue, new ones grow from zero.
    await tester.pumpWidget(app([5, 5, 8]));
    expect(now, [5, 5, 0]);
    await tester.pumpAndSettle();
    expect(now, [5, 5, 8]);
  });
}
