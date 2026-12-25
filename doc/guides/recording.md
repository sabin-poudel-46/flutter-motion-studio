# Recording the GIFs

Requires `ffmpeg` on the path. From `example/`:

```bash
flutter test tool/record_gifs.dart                          # all of them
ONLY=like-button,otp-input flutter test tool/record_gifs.dart
SHARDS=4 SHARD=0 flutter test tool/record_gifs.dart         # one of four
flutter test tool/generate_docs.dart
```

Start parallel shards a second or two apart; they share a build folder.

## How it works

These are renders of the running component, not screen captures. The recorder
mounts the showcase's own preview stage, plays the component's gesture script as
real pointer events, and saves the stage after every frame. It uses Flutter's
test clock, so each frame is exactly 20 ms apart however slow the machine is, and
nothing is dropped.

- 540 × 600 pixels, the 360 × 400 stage at 1.5×
- 50 frames per second, the fastest rate GIF viewers honour. Full-canvas gradient
  effects use 25 to keep their size reasonable.
- One palette per clip, so colours do not flicker

Motion graphics change every pixel of every frame, which GIF stores badly. They
use 450 × 500 pixels and 25 frames per second. Changes too small to see are
dropped, and an endless scene is cross-faded from its end into its beginning, so
the loop has no visible cut. That blend is in the recording only.

The headless renderer is Skia, while phones use Impeller. Differences are rare
but real, so also run the integration test on a device before trusting a new
effect. One found that way: an image drawn with both a colour filter and
`BlendMode.plus` adds in Skia and overwrites in Impeller. Use a layer per colour.

## Check the result

Watch each new GIF through once. Look for a blank first frame, a gesture that
misses its target, clipped shadows, and an ending that jumps when it loops.

Screenshots are made by `flutter test tool/take_screenshots.dart`.
