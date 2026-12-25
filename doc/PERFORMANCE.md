# Performance

Frame times of 31 of the 38 motion graphics, measured with
[`example/tool/profile.dart`](../example/tool/profile.dart).

## Conditions

- Apple M5 Pro, macOS 26.5, Flutter 3.44.4, **profile mode**
- One piece at a time in an 800 × 600 window at 2×, with nothing else on it
- Each plays its own demo, touches included, for about eight seconds

**This is a fast desktop computer, not a phone.** The numbers show what is heavy
relative to the rest and that nothing stalls. They do not tell you the frame rate
on a phone: nothing has been measured on one. Run the same tool on yours:

```bash
cd example
flutter run --profile -d <device> -t tool/profile.dart
```

## Results

Milliseconds at the median, the 90th and the 99th percentile. *Build* is the time
on the UI thread, where simulations and meshes are computed. *Raster* is the time
the raster thread spends preparing and submitting the drawing. The GPU's own work
comes after that and is **not included**, which matters most for shaders. A frame has 16.7 ms at 60 Hz and 8.3 ms at 120 Hz.

| Piece | Build p50 / p90 / p99 | Raster p50 / p90 / p99 | Frames over 16.7 ms |
| --- | --: | --: | --: |
| [flow-lines](animations/generative/flow-lines.md) | 0.8 / 1.4 / 1.5 | 6.0 / 10.6 / 11.3 | 3 of 712 |
| [living-contours](animations/generative/living-contours.md) | 2.1 / 2.3 / 2.5 | 5.6 / 6.1 / 6.6 | 1 of 972 |
| [water-ripple](animations/fluid/water-ripple.md) | 0.3 / 0.5 / 0.6 | 1.3 / 1.7 / 2.3 | 0 of 975 |
| [ink-water](animations/fluid/ink-water.md) | 0.2 / 0.3 / 0.4 | 0.5 / 0.7 / 0.8 | 0 of 962 |
| [liquid-metal](animations/fluid/liquid-metal.md) | 0.2 / 0.3 / 0.4 | 0.4 / 0.7 / 0.8 | 0 of 974 |
| [particle-figure](animations/particles/particle-figure.md) | 0.6 / 0.8 / 1.0 | 0.9 / 1.3 / 1.5 | 0 of 975 |
| [disintegrate](animations/particles/disintegrate.md) | 1.4 / 1.7 / 1.9 | 0.6 / 0.7 / 1.1 | 0 of 658 |
| [murmuration](animations/particles/murmuration.md) | 0.6 / 0.6 / 0.7 | 2.2 / 2.3 / 2.6 | 1 of 975 |
| [fireflies](animations/particles/fireflies.md) | 0.3 / 0.4 / 0.5 | 1.0 / 1.4 / 1.7 | 0 of 974 |
| [northern-lights](animations/backdrops/northern-lights.md) | 0.2 / 0.3 / 0.4 | 0.5 / 0.7 / 0.9 | 0 of 973 |
| [silk-gradient](animations/backdrops/silk-gradient.md) | 0.7 / 1.0 / 1.3 | 0.5 / 0.8 / 1.1 | 0 of 973 |
| [light-shafts](animations/backdrops/light-shafts.md) | 0.3 / 0.4 / 0.5 | 0.9 / 1.2 / 1.5 | 0 of 974 |
| [dot-globe](animations/dimension/dot-globe.md) | 0.7 / 0.9 / 1.1 | 1.2 / 1.8 / 2.1 | 0 of 962 |
| [knot-ribbon](animations/dimension/knot-ribbon.md) | 1.5 / 1.7 / 1.9 | 0.4 / 0.9 / 1.2 | 1 of 972 |
| [block-field](animations/dimension/block-field.md) | 0.5 / 0.6 / 0.8 | 0.6 / 0.8 / 1.0 | 0 of 961 |
| [plasma-globe](animations/light/plasma-globe.md) | 0.3 / 0.4 / 0.5 | 3.0 / 3.2 / 3.5 | 4 of 957 |
| [holo-foil](animations/light/holo-foil.md) | 0.4 / 0.5 / 0.7 | 1.1 / 1.4 / 1.7 | 1 of 970 |
| [light-painting](animations/touch/light-painting.md) | 0.5 / 0.8 / 1.1 | 0.7 / 1.1 / 1.4 | 1 of 952 |
| [elastic-picture](animations/touch/elastic-picture.md) | 0.6 / 0.7 / 1.0 | 1.4 / 1.6 / 2.5 | 0 of 647 |
| [burn-through](animations/scenes/burn-through.md) | 0.2 / 0.3 / 0.5 | 0.6 / 0.8 / 1.6 | 0 of 898 |
| [tile-turn](animations/scenes/tile-turn.md) | 0.3 / 0.5 / 0.7 | 0.8 / 1.3 / 1.7 | 1 of 655 |
| [crt-screen](animations/digital/crt-screen.md) | 0.2 / 0.4 / 0.5 | 0.6 / 0.8 / 0.9 | 0 of 973 |
| [halftone-picture](animations/digital/halftone-picture.md) | 0.2 / 0.5 / 0.6 | 0.6 / 0.8 / 1.0 | 0 of 855 |
| [kaleidoscope](animations/digital/kaleidoscope.md) | 0.2 / 0.3 / 0.5 | 0.5 / 0.7 / 0.8 | 0 of 975 |
| [glitch-burst](animations/digital/glitch-burst.md) | 0.2 / 0.3 / 0.4 | 0.6 / 1.1 / 1.7 | 0 of 236 |
| [daybreak](animations/compositions/daybreak.md) | 0.2 / 0.3 / 0.4 | 2.2 / 2.5 / 2.9 | 0 of 975 |
| [genesis](animations/compositions/genesis.md) | 1.4 / 1.6 / 2.1 | 0.8 / 1.2 / 2.0 | 0 of 975 |
| [title-sequence](animations/compositions/title-sequence.md) | 0.2 / 0.3 / 0.4 | 0.8 / 1.9 / 3.1 | 0 of 962 |
| [planet-dance](animations/compositions/planet-dance.md) | 0.3 / 0.4 / 0.5 | 0.9 / 1.4 / 1.8 | 0 of 974 |
| [deep-field](animations/compositions/deep-field.md) | 0.5 / 0.6 / 0.7 | 1.2 / 1.8 / 2.6 | 0 of 975 |
| [tide-change](animations/compositions/tide-change.md) | 0.6 / 0.7 / 0.7 | 2.3 / 2.5 / 2.9 | 2 of 706 |

The process used 146 to 236 MB of memory, engine, fonts and showcase
included. GPU time and allocations per frame were not measured.

## What to take from it

- **Flow lines** is the heaviest to draw: it strokes hundreds of curves and passes
  8.3 ms while it does. On a 120 Hz screen it will skip frames.
- **Living contours** traces its lines anew for every frame, and **Plasma globe**
  blurs. Give each a screen, or a small box.
- **Shader pieces** look nearly free here because their cost is on the GPU, which
  this table does not show. It grows with their area. Deep field, Ink in water and
  Liquid metal compute the most for each pixel: try those first on your slowest
  phone.
- **Particles** and **meshes** are the other way round: the UI thread does the
  work, and `count`, `particles` or `dots` control it.
- Pieces that come to rest stop asking for frames. Continuous ones have a `speed`,
  `drift` or `sway` that stops the clock at zero.

## Fixed because of these measurements

- `TileTurn` took up to 34 ms to draw a frame, with a costly image filter on every
  tile. With a cheaper one the 99th percentile is under 2 ms.
- Removing a widget while a finger was still on it threw an exception in many of
  the new pieces and in five older components. Every component is now tested for it.
