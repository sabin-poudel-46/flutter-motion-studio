# Architecture

```
lib/
  flutter_motion_studio.dart     public exports
  src/core/motion.dart           springs, curves, reduced motion, MotionScope
  src/core/clock.dart            frame clocks for simulations and stories
  src/core/shading.dart          fragment shaders, with a fallback
  src/core/changeover.dart       replacing one child with the next
  src/core/particles.dart        many points in one draw call
  src/core/space.dart            perspective and spinning
  src/core/noise.dart            smooth noise
  src/<category>/<component>.dart
shaders/                         fragment shaders
example/
  lib/catalog/                   one MotionEntry per component
  tool/                          generators
doc/
  animations/<category>/<id>.md  generated
  assets/animations/<category>/<id>.gif
```

## Rules for components

1. Import Flutter, `material_ui` and files from `core`, nothing else. This keeps every component
   copyable. Only compositions may import other components.
2. Mix in `MotionTickers`, never Flutter's own ticker providers, so that
   `MotionScope` reaches the component. Only what measures real time may differ.
   Drive motion through `Motion.drive`, `Motion.play` and `Motion.loop`, or
   through `SpringBuilder`. They handle reduced motion.
3. Dispose every controller, ticker and focus node you create, and none you were
   given.
4. Stop asking for frames at rest. A ticker that only animates sometimes must
   sleep in between.
5. Rebuild the smallest subtree: paint from the animation with
   `CustomPainter(repaint:)`, or pass `child` through the builder.
6. Prefer real outlines to blur-and-threshold effects. Impeller blurs at reduced
   resolution, and a threshold makes that visible as pixels.
7. Document every parameter. The property tables come from those comments and
   generation fails without them.
8. Expect events after you are gone. A finger that is down keeps reporting to a
   widget that has been removed: check `mounted` before using `context`.

## Motion graphics

Mix `SceneClock` into the state, move things in `advance(dt)` and paint from
`frame`. Say in `awake` whether there is anything left to do; the clock sleeps
otherwise. With reduced motion it never runs, and `settle()` puts the scene in a
state worth looking at. `StoryClock` adds a length, an end and `restart()`.

```dart
class _RainState extends State<Rain>
    with MotionTickers, SceneClock {
  @override
  void advance(double dt) => _fall(dt);

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: RainPainter(this, repaint: frame));
}
```

### Shaders

A shader lives in `shaders/<name>.frag` and starts with `uniform vec2 uSize`.
`ShaderCanvas` fills a box with it, and `ShaderEffect` runs a picture of its child
through it. Both need a `fallback`, which is also shown while the shader loads. Set
`MotionShaders.enabled = false` to see it.

Shaders have to compile for every backend: no derivatives, loops with constant
bounds, and `sampler2D` only. When reading an image, flip `y` under
`IMPELLER_TARGET_OPENGLES`.

### Compositions

Every composition has a beginning, a middle and an end, and says in its entry what
they are. Prefer positions that follow from the time alone, as in `Genesis`: any
moment can then be drawn, and replaying is setting the time to zero.

## One catalog, many consumers

A `MotionEntry` holds a component's text, demo, controls, code sample and a
`MotionScript`: a list of real pointer gestures. The app's autoplay, the GIF
recorder and the tests all play the same script, so what you see in the docs is
what the tests exercise.

Pausing and slow motion use Flutter's global `timeDilation`, the only clock that
reaches controllers owned by a component. It is restored when the preview closes.

## Adding a component

1. Write `lib/src/<category>/<name>.dart` and export it. List a new shader under
   `flutter: shaders:` in `pubspec.yaml`.
2. Add its entry to `example/lib/catalog/<category>.dart`.
3. From `example/`:

```bash
dart run tool/generate_properties.dart
flutter test tool/generate_snippets.dart
ONLY=<id> flutter test tool/record_gifs.dart
flutter test tool/generate_docs.dart
flutter test
```

The matrix picks up the new entry by itself.
