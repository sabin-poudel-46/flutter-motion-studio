import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

/// Remembers what it was asked, and overshoots by a third on the way.
class _Spy extends Curve {
  final asked = <double>[];

  @override
  double transformInternal(double t) {
    asked.add(t);
    return Curves.elasticOut.transform(t);
  }
}

Widget _page(bool on) => ColoredBox(
  key: ValueKey(on),
  color: on ? Colors.teal : Colors.amber,
  child: const SizedBox.expand(),
);

void main() {
  final pieces = <String, Widget Function(Curve curve, bool on)>{
    'BurnThrough': (curve, on) => BurnThrough(curve: curve, child: _page(on)),
    'FlowProgressBar': (curve, on) =>
        FlowProgressBar(curve: curve, value: on ? 1 : 0.1),
    'FocusParagraphs': (curve, on) => FocusParagraphs(
      curve: curve,
      paragraphs: [for (var i = 0; i < 20; i++) 'Paragraph $i. ' * 12],
      current: on ? 12 : 0,
      onFocus: (_) {},
    ),
    'HalftonePicture': (curve, on) =>
        HalftonePicture(curve: curve, printed: on, child: _page(true)),
    'HeatGrid': (curve, on) =>
        HeatGrid(curve: curve, values: const [0, 0.2, 0.5, 0.9, 1, 0.3, 0.7]),
    'MembershipCard': (curve, on) => MembershipCard(
      curve: curve,
      active: on,
      title: 'Reader',
      status: 'Since May',
    ),
    'PollBars': (curve, on) => PollBars(
      curve: curve,
      options: const ['Yes', 'No'],
      votes: const [30, 1],
      chosen: on ? 0 : null,
      onVote: (_) {},
    ),
    'SunArc': (curve, on) => SunArc(curve: curve, position: on ? 0.9 : 0.1),
    'TileTurn': (curve, on) => TileTurn(curve: curve, child: _page(on)),
    'TrendChart': (curve, on) => TrendChart(
      curve: curve,
      values: const [3, 5, 4, 8],
      header: (_, i) => Text('$i'),
    ),
    'UnlockText': (curve, on) => UnlockText(
      curve: curve,
      text: 'One two three four five six seven eight nine ten',
      unlocked: on,
    ),
    'WaveProgress': (curve, on) =>
        WaveProgress(curve: curve, value: on ? 1 : 0.2),
  };

  for (final MapEntry(key: name, value: build) in pieces.entries) {
    testWidgets('$name follows its curve, overshoot included', (tester) async {
      final spy = _Spy();
      Widget at({required bool on}) =>
          host(SizedBox(width: 320, height: 420, child: build(spy, on)));
      await tester.pumpWidget(at(on: false));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(at(on: true));
      for (var i = 0; i < 160; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(spy.asked.toSet().length, greaterThan(8));
    });
  }
}
