# Status

## 0.3.0 checklist

- [x] 168 components in 30 categories, each in its own file
- [x] Showcase: search, category, complexity and technique filters, live
      controls, playback, code, light and dark
- [x] A GIF and a documentation page for every component
- [x] Component matrix: motion from start to rest, both themes, rapid
      interruption, disposal before use and mid-flight, reduced motion, controls at both
      extremes, small and large screens, large text, labelled tap targets
- [x] Every code sample compiled and mounted
- [x] Every demo played to the end on an iPhone 17 Pro simulator (iOS 26.5)
- [x] `flutter analyze` clean for the package and the example

## Known limitations

- **Tested on the iOS simulator only.** The Android, web and macOS apps
  build, but have not been run. Nothing has been run on a physical device.
- **No frame-time measurements.** The performance notes describe how each
  component is built. Profile on your own target devices.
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
- **The repository is about 190 MB**, nearly all of it GIFs.
