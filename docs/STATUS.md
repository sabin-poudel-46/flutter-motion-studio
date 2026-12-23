# Status

## 0.4.0 checklist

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
      labelled tap targets
- [x] Every shader piece also tested with shaders switched off
- [x] Every code sample compiled and mounted
- [x] Frame times measured in profile mode on macOS
- [x] Every demo played to the end on an iPhone 17 Pro simulator (iOS 26.5)
- [x] `flutter analyze` clean for the package and the example

## Known limitations

- **Tested on the iOS simulator and macOS only.** The Android and web apps
  build, but have not been run, so shaders are unproven there. Nothing has been
  run on a phone or tablet.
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
- **Not on pub.dev.** Install from GitHub for now.
- **`ArcHero` leaves its duration to the route**, as `Hero` does, so reduced
  motion has to be handled by the route you push.
- **The showcase is in English**, and right-to-left layouts are untested.
- **Pausing in the showcase uses `timeDilation`**, which slows the whole app,
  including page transitions, until the preview closes.
- **The repository is about 350 MB**, nearly all of it GIFs.
