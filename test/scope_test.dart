import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 10);

/// Exposes a one-second controller, and counts what it is told.
class _Probe extends StatefulWidget {
  const _Probe({super.key});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with MotionTickers {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addStatusListener(statuses.add);
  final statuses = <AnimationStatus>[];

  @override
  void initState() {
    super.initState();
    controller.forward();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// Records every step of a [SceneClock].
class _Scene extends StatefulWidget {
  const _Scene({super.key});

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with MotionTickers, SceneClock {
  final steps = <double>[];

  @override
  void advance(double dt) => steps.add(dt);

  @override
  Widget build(BuildContext context) => const SizedBox();
}

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += _frame.inMilliseconds) {
    await tester.pump(_frame);
  }
}

void main() {
  late GlobalKey<_ProbeState> key;
  setUp(() => key = GlobalKey());
  double value() => key.currentState!.controller.value;

  Widget scope({
    bool paused = false,
    double speed = 1,
    Duration delay = Duration.zero,
    bool reduceMotion = false,
    Widget? child,
  }) => MaterialApp(
    home: MotionScope(
      paused: paused,
      speed: speed,
      delay: delay,
      reduceMotion: reduceMotion,
      child: child ?? _Probe(key: key),
    ),
  );

  testWidgets('without a scope, tickers keep normal time', (tester) async {
    await tester.pumpWidget(_Probe(key: key));
    await _run(tester, 500);
    expect(value(), moreOrLessEquals(0.5, epsilon: 0.011));
  });

  testWidgets('speed scales time', (tester) async {
    for (final speed in [0.25, 0.5, 1.5]) {
      key = GlobalKey();
      await tester.pumpWidget(scope(speed: speed));
      await _run(tester, 500);
      expect(value(), moreOrLessEquals(0.5 * speed, epsilon: 0.02));
    }
  });

  testWidgets('a change of speed never jumps', (tester) async {
    await tester.pumpWidget(scope());
    await _run(tester, 400);
    final before = value();
    await tester.pumpWidget(scope(speed: 0.1));
    await _run(tester, 100);
    expect(value() - before, inInclusiveRange(0.005, 0.03));
  });

  testWidgets('a pause leaves no gap and asks for no frames', (tester) async {
    await tester.pumpWidget(scope());
    await _run(tester, 300);
    await tester.pumpWidget(scope(paused: true));
    final held = value();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pump(const Duration(seconds: 5));
    expect(value(), held);
    await tester.pumpWidget(scope());
    await _run(tester, 200);
    expect(value(), moreOrLessEquals(held + 0.2, epsilon: 0.03));
  });

  testWidgets('a delay holds the first frame, then plays', (tester) async {
    await tester.pumpWidget(scope(delay: const Duration(milliseconds: 600)));
    await _run(tester, 590);
    expect(value(), 0);
    await _run(tester, 510);
    expect(value(), moreOrLessEquals(0.5, epsilon: 0.04));
  });

  testWidgets('a scope removed during its delay leaves no timer', (
    tester,
  ) async {
    await tester.pumpWidget(scope(delay: const Duration(seconds: 3)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('finishes once when far above normal speed', (tester) async {
    await tester.pumpWidget(scope(speed: 40));
    await _run(tester, 200);
    expect(value(), 1);
    expect(key.currentState!.statuses, [
      AnimationStatus.forward,
      AnimationStatus.completed,
    ]);
  });

  testWidgets('a restart from its own callback starts from zero', (
    tester,
  ) async {
    await tester.pumpWidget(scope(speed: 8));
    final controller = key.currentState!.controller;
    var runs = 0;
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && ++runs == 1) {
        controller.forward(from: 0);
      }
    });
    while (runs == 0) {
      await tester.pump(_frame);
    }
    expect(controller.value, lessThan(0.1));
    await _run(tester, 200);
    expect(runs, 2);
  });

  testWidgets('scopes nest', (tester) async {
    Widget nested({required bool paused}) => scope(
      speed: 0.5,
      paused: paused,
      child: MotionScope(speed: 0.5, child: _Probe(key: key)),
    );
    await tester.pumpWidget(nested(paused: false));
    await _run(tester, 400);
    expect(value(), moreOrLessEquals(0.1, epsilon: 0.01));
    await tester.pumpWidget(nested(paused: true));
    final held = value();
    await _run(tester, 400);
    expect(value(), held);
  });

  testWidgets('simulations keep small steps at high speed', (tester) async {
    final scene = GlobalKey<_SceneState>();
    await tester.pumpWidget(scope(speed: 10, child: _Scene(key: scene)));
    await _run(tester, 300);
    final state = scene.currentState!;
    expect(state.time, moreOrLessEquals(3, epsilon: 0.2));
    expect(state.steps.every((dt) => dt <= 0.05), isTrue);
  });

  testWidgets('reduceMotion applies here only, and never overrules', (
    tester,
  ) async {
    late bool inside;
    final probe = Builder(
      builder: (context) {
        inside = Motion.reduced(context);
        return const SizedBox();
      },
    );
    await tester.pumpWidget(scope(reduceMotion: true, child: probe));
    expect(inside, isTrue);
    await tester.pumpWidget(scope(child: probe));
    expect(inside, isFalse);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MotionScope(child: probe),
      ),
    );
    expect(inside, isTrue);
  });

  testWidgets('implicit durations follow the speed', (tester) async {
    late Duration time;
    await tester.pumpWidget(
      scope(
        speed: 0.5,
        child: Builder(
          builder: (context) {
            time = Motion.duration(context, const Duration(milliseconds: 200));
            return const SizedBox();
          },
        ),
      ),
    );
    expect(time, const Duration(milliseconds: 400));
  });

  testWidgets('a widget keeps its place when moved between scopes', (
    tester,
  ) async {
    await tester.pumpWidget(scope());
    await _run(tester, 300);
    final before = value();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: MotionScope(speed: 0.5, child: _Probe(key: key)),
        ),
      ),
    );
    await _run(tester, 200);
    expect(value(), moreOrLessEquals(before + 0.1, epsilon: 0.03));
  });
}
