# Status

## 0.5.0 checklist

- [x] 206 components in 41 categories, each in its own file
- [x] 38 motion graphics, six of them compositions
- [x] Showcase: search, category, complexity and technique filters, motion
      graphics filter, full-screen preview, live controls, playback, code, light
      and dark
- [x] A GIF and a documentation page for every component, and every new GIF
      looked at
- [x] Component matrix: motion from start to rest, both themes, rapid
      interruption, disposal before use, mid-flight and under a finger, reduced
      motion, controls at both extremes, small and large screens, large text,
      right to left, paused, a tenth and six times the speed, labelled tap targets
- [x] Every shader piece also tested with shaders switched off
- [x] Every code sample compiled and mounted, and every link in the docs checked
- [x] Frame times measured in profile mode on macOS
- [x] Every demo played to the end on an iPhone 17 Pro simulator (iOS
      26.5), an Android 17 emulator and in Chrome 159
- [x] Package tests pass on Flutter 3.47.0 and 3.50.4, with the oldest and the newest
      `material_ui`
- [x] `flutter analyze` clean for the package and the example

## Known limitations

- **`MotionScope` does not reach routes, dialogs and sheets**, and Flutter's own
  implicit widgets may have finished their short fades when a pause ends.
- **No physical phone or tablet has been used**, only simulators and emulators.
  Windows and Linux are supported by the framework and have not been run.
- **Frame times are from a fast desktop Mac**, for 31 motion graphics. See
  [Performance](PERFORMANCE.md) and profile on your own target devices.
- **`FlowLines` is heavy.** It can miss the 8.3 ms of a 120 Hz screen even on that
  Mac.
- **Shader effects cannot capture platform views**, such as maps and web views,
  and draw a child at the size it is laid out.
- **Security components are pictures, not protection.** They show a result your
  code reports. `SpoilerVeil` keeps text from onlookers; it does not secure data.
- **Reading components are for a page at a time.** `ReflowText`,
  `HighlightText`, `CorrectableText` and `UnlockText` lay out their whole text at
  once. `PageCurl` turns pages you have already divided; it does not paginate.
- **`UnlockText` hides text, it does not protect it.** Do not send locked text to
  the app before access is confirmed.
- **Wellness components are not medical devices.** `PulseTrace` draws a stylised
  beat at a rate you give it, not a recording.
- **GIFs are headless renders** of the running component, not screen captures.
  See [Recording](guides/recording.md).
- **`ArcHero` leaves its duration to the route**, as `Hero` does, so reduced
  motion has to be handled by the route you push.
- **Right-to-left layouts are tested for errors, not for looks.** Many drawings are
  not mirrored. The showcase is in English.
- **Pausing in the showcase uses `timeDilation`**, which slows the whole app,
  including page transitions, until the preview closes.
- **The repository is about 350 MB**, nearly all of it GIFs.
