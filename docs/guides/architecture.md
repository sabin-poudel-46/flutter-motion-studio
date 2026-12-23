# Architecture

```
lib/
  flutter_motion_studio.dart     public exports
  src/core/motion.dart           springs, curves, reduced-motion helpers
  src/<category>/<component>.dart
example/
  lib/catalog/                   one MotionEntry per component
  tool/                          generators
docs/
  animations/<category>/<id>.md  generated
  assets/animations/<category>/<id>.gif
```

## Rules for components

1. Import Flutter and `core/motion.dart`, nothing else. This keeps every file
   copyable.
2. Drive motion through `Motion.drive`, `Motion.play` and `Motion.loop`, or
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

## One catalog, many consumers

A `MotionEntry` holds a component's text, demo, controls, code sample and a
`MotionScript`: a list of real pointer gestures. The app's autoplay, the GIF
recorder and the tests all play the same script, so what you see in the docs is
what the tests exercise.

Pausing and slow motion use Flutter's global `timeDilation`, the only clock that
reaches controllers owned by a component. It is restored when the preview closes.

## Adding a component

1. Write `lib/src/<category>/<name>.dart` and export it.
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
