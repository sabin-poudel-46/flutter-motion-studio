## 0.4.0

- 38 motion graphics in eleven new categories: generative, fluid, particles,
  backdrops, dimension, kinetic type, light, touch, scenes, digital and
  compositions. The total is now 206.
- Six compositions with a beginning, a middle and an end: `Daybreak`, `Genesis`,
  `TitleSequence`, `PlanetDance`, `DeepField` and `TideChange`.
- Thirteen fragment shaders, each with a simpler picture where they cannot run.
- New building blocks: `SceneClock`, `StoryClock`, `ShaderCanvas`,
  `ShaderEffect`, `CapturedChild`, `ChangeoverState`, `ParticlePool`,
  `SmoothNoise`, `Camera3` and `Spin`.
- Showcase: a filter for motion graphics and a full-screen preview.
- Frame times measured in profile mode, with the tool to repeat it.
- Fixed: `DotField`, `GlassPanel`, `MagneticButton`, `HoldToConfirm` and
  `FoldingCalendar` threw when they were removed while a finger was on them.

## 0.3.0

- 34 new components in nine new categories: reading, discovery, writing,
  collections, community, goals and habits, publishing and access, notices, and
  paper and ink. The total is now 168.
- `Motion.report`, which calls back safely while a frame is being built.
- Fixed: with reduced motion, completion callbacks that call `setState` threw
  because they ran while the parent was building. This affected every component
  that reports when it has finished.
- Fixed: with reduced motion, components that replay reported only their first
  run.
- Fixed: the simulator test dropped the demos' own touches, so it only proved
  that each demo loaded. It now delivers them and checks that they land.

## 0.2.0

- 57 new components in 14 new categories: shopping, finance, travel, messaging,
  media, charts, learning, wellness, weather, productivity, gaming, security,
  assistants and smart home. The total is now 134.
- `ValuesBuilder`, an implicit animation for lists of numbers.
- Showcase: a scrolling category strip and a category browser with counts.
- Fixed: `Motion.drive` no longer reports arrival when nothing had to move.
- Fixed: components that check the length of a list, such as `LiquidNavBar`, can
  be created with `const`.

## 0.1.0

First release.

- 77 components across authentication, profile, navigation, settings, loading,
  microinteractions and creative effects.
- `Motion`, `MotionSprings`, `MotionCurves`, `SpringBuilder` and `MotionSize`
  helpers.
- Reduced-motion support in every component.
- Showcase app with search, filters, live property controls, playback at four
  speeds and copyable code.
- Documentation page and GIF for every component, generated from the same
  catalog that drives the app.
