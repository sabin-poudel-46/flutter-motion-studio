# Flutter Motion Studio

**206 animated widgets and routes you can drop into a Flutter app**, from sign-in,
charts, chat and checkout to shaders, particles and complete 3D scenes. Each one
is customizable, survives interruption, respects reduced motion, and is tested
through the same set of demanding scenarios.

<!-- art:start -->
<table>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/compositions/title-sequence.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/compositions/title-sequence.gif" alt="Title sequence"></a><br><b>Title sequence</b> · Compositions<br><code>TitleSequence</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/scenes/burn-through.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/scenes/burn-through.gif" alt="Burn through"></a><br><b>Burn through</b> · Scene changes<br><code>BurnThrough</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/kinetic/sliced-text.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/kinetic/sliced-text.gif" alt="Sliced headline"></a><br><b>Sliced headline</b> · Kinetic type<br><code>SlicedText</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/light/plasma-globe.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/light/plasma-globe.gif" alt="Plasma globe"></a><br><b>Plasma globe</b> · Light and energy<br><code>PlasmaGlobe</code></td>
  </tr>
</table>
<!-- art:end -->

- **Made for real interfaces.** Pass a value and it animates; change your mind half
  way and it turns round smoothly.
- **Yours to style.** Colours, sizes, timing, easing and more, with defaults
  that follow your theme in light and dark.
- **No lifecycle to manage.** Components create and dispose their own controllers.
  One [`MotionScope`](#control-playback) pauses, slows or delays any of them.
- **Accessible.** Reduced motion, screen reader labels and large text.
- **Light on dependencies.** Flutter and its own `material_ui`, nothing else.

## Install

```bash
flutter pub add flutter_motion_studio material_ui
```

| | |
| --- | --- |
| Flutter | 3.47 or later (Dart 3.13) |
| Platforms | Android, iOS, macOS, web, Windows, Linux. See [what has been run](#platforms). |

> **Coming from `package:flutter/material.dart`?** Flutter has moved Material to
> the `material_ui` package, and this package uses it. Move your app over first,
> or components will not find your theme:
> `dart fix --apply --code=migrate_design_widgets`
> ([Flutter's guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)).

## Quick start

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: Scaffold(body: Demo())));

class Demo extends StatefulWidget {
  const Demo({super.key});

  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  bool _liked = false;

  @override
  Widget build(BuildContext context) => Center(
    child: LikeButton(
      liked: _liked,
      onChanged: (liked) => setState(() => _liked = liked),
    ),
  );
}
```

You hold the value, the component holds the animation. That works the same with
`setState`, Provider, Riverpod or Bloc.

## Customize

Every component has sensible defaults and options that suit what it does:

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

class Styled extends StatelessWidget {
  const Styled({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      LikeButton(
        liked: true,
        onChanged: (_) {},
        size: 64,
        color: Colors.deepOrange,
        burstColors: const [Colors.amber, Colors.deepOrange, Colors.pink],
        duration: const Duration(milliseconds: 700),
      ),
      const FlowProgressBar(
        value: 0.6,
        color: Colors.teal,
        duration: Duration(milliseconds: 900),
        curve: Curves.easeOutBack,
      ),
      const GooeyLoader(size: 90, drops: 4, viscosity: 0.8),
    ],
  );
}
```

The page of each component lists all of its parameters with their defaults, and
the [showcase](#showcase) lets you tune them and copy the result.

## Control playback

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

class Intro extends StatelessWidget {
  const Intro({super.key, required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) => MotionScope(
    paused: !visible,
    speed: 0.5,
    delay: const Duration(milliseconds: 300),
    child: const Daybreak(),
  );
}
```

A pause asks for no frames, and resuming carries on from the same moment. Scopes
work on anything from one button to a whole screen. Where a component accepts a
controller, such as `ConfettiBurst`, the controller you create is yours to dispose.
[More about playback](doc/guides/integration.md#playback)

Routes are pushed like any other and return their result:

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

Future<bool?> openEditor(BuildContext context, Widget editor) =>
    Navigator.of(context).push(
      SharedAxisRoute<bool>(builder: (_) => editor),
    );
```

## Gallery

A selection. Every component has its own page with a GIF, a compiled example and all
its parameters in the **[full catalogue](doc/animations/README.md)**.

<!-- gallery:start -->
<table>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/authentication/signup-transition.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/authentication/signup-transition.gif" alt="Login to sign-up morph"></a><br><b>Login to sign-up morph</b> · Authentication<br><code>AuthModeMorph</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/settings/day-night-toggle.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/settings/day-night-toggle.gif" alt="Day and night toggle"></a><br><b>Day and night toggle</b> · Settings and UI<br><code>DayNightToggle</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/charts/morph-chart.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/charts/morph-chart.gif" alt="Bars to line"></a><br><b>Bars to line</b> · Charts<br><code>MorphChart</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/gaming/treasure-chest.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/gaming/treasure-chest.gif" alt="Treasure chest"></a><br><b>Treasure chest</b> · Games<br><code>TreasureChest</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/travel/split-flap.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/travel/split-flap.gif" alt="Split-flap board"></a><br><b>Split-flap board</b> · Maps and travel<br><code>SplitFlap</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/security/padlock-morph.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/security/padlock-morph.gif" alt="Padlock"></a><br><b>Padlock</b> · Security<br><code>PadlockMorph</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/messaging/reaction-picker.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/messaging/reaction-picker.gif" alt="Reaction picker"></a><br><b>Reaction picker</b> · Messaging<br><code>ReactionPicker</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/paper/wax-seal.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/paper/wax-seal.gif" alt="Wax seal"></a><br><b>Wax seal</b> · Paper and ink<br><code>WaxSeal</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/home/thermostat-dial.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/home/thermostat-dial.gif" alt="Thermostat dial"></a><br><b>Thermostat dial</b> · Smart home<br><code>ThermostatDial</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/wellness/water-fill.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/wellness/water-fill.gif" alt="Water fill"></a><br><b>Water fill</b> · Wellness<br><code>WaterFill</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/commerce/cart-flight.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/commerce/cart-flight.gif" alt="Cart flight"></a><br><b>Cart flight</b> · Shopping<br><code>CartFlight</code></td>
    <td width="50%" valign="top"><a href="https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/microinteractions/like-button.md"><img src="https://raw.githubusercontent.com/sabin-poudel-46/flutter-motion-studio/main/doc/assets/animations/microinteractions/like-button.gif" alt="Like button"></a><br><b>Like button</b> · Microinteractions<br><code>LikeButton</code></td>
  </tr>
</table>
<!-- gallery:end -->

## Categories

<!-- counts:start -->
| Category | Components | Implicit ◇ | Explicit ◆ |
| --- | --: | --: | --: |
| [Authentication](doc/animations/authentication/README.md) | 12 | 3 | 9 |
| [Profile](doc/animations/profile/README.md) | 11 | 5 | 6 |
| [Navigation](doc/animations/navigation/README.md) | 12 | 2 | 10 |
| [Settings and UI](doc/animations/settings/README.md) | 14 | 5 | 9 |
| [Loading](doc/animations/loading/README.md) | 5 | 0 | 5 |
| [Microinteractions](doc/animations/microinteractions/README.md) | 10 | 5 | 5 |
| [Creative](doc/animations/advanced/README.md) | 13 | 4 | 9 |
| [Shopping](doc/animations/commerce/README.md) | 5 | 2 | 3 |
| [Finance](doc/animations/finance/README.md) | 5 | 2 | 3 |
| [Maps and travel](doc/animations/travel/README.md) | 5 | 3 | 2 |
| [Messaging](doc/animations/messaging/README.md) | 5 | 0 | 5 |
| [Audio and media](doc/animations/media/README.md) | 4 | 2 | 2 |
| [Charts](doc/animations/charts/README.md) | 5 | 3 | 2 |
| [Learning](doc/animations/learning/README.md) | 4 | 2 | 2 |
| [Wellness](doc/animations/wellness/README.md) | 3 | 0 | 3 |
| [Weather](doc/animations/weather/README.md) | 3 | 1 | 2 |
| [Productivity](doc/animations/productivity/README.md) | 4 | 0 | 4 |
| [Games](doc/animations/gaming/README.md) | 4 | 0 | 4 |
| [Security](doc/animations/security/README.md) | 4 | 0 | 4 |
| [AI assistants](doc/animations/assistant/README.md) | 3 | 0 | 3 |
| [Smart home](doc/animations/home/README.md) | 3 | 2 | 1 |
| [Reading](doc/animations/reading/README.md) | 6 | 1 | 5 |
| [Discovery](doc/animations/discovery/README.md) | 2 | 1 | 1 |
| [Writing](doc/animations/writing/README.md) | 5 | 2 | 3 |
| [Collections](doc/animations/collections/README.md) | 4 | 2 | 2 |
| [Community](doc/animations/community/README.md) | 4 | 4 | 0 |
| [Goals and habits](doc/animations/achievements/README.md) | 2 | 0 | 2 |
| [Publishing and access](doc/animations/publishing/README.md) | 4 | 3 | 1 |
| [Notices](doc/animations/feedback/README.md) | 3 | 1 | 2 |
| [Paper and ink](doc/animations/paper/README.md) | 4 | 3 | 1 |
| [Generative art](doc/animations/generative/README.md) | 3 | 0 | 3 |
| [Fluid and ripples](doc/animations/fluid/README.md) | 3 | 0 | 3 |
| [Particles](doc/animations/particles/README.md) | 4 | 0 | 4 |
| [Cinematic backdrops](doc/animations/backdrops/README.md) | 3 | 0 | 3 |
| [Depth and 3D](doc/animations/dimension/README.md) | 3 | 0 | 3 |
| [Kinetic type](doc/animations/kinetic/README.md) | 3 | 0 | 3 |
| [Light and energy](doc/animations/light/README.md) | 3 | 0 | 3 |
| [Touch art](doc/animations/touch/README.md) | 3 | 0 | 3 |
| [Scene changes](doc/animations/scenes/README.md) | 3 | 0 | 3 |
| [Screen and optics](doc/animations/digital/README.md) | 4 | 0 | 4 |
| [Compositions](doc/animations/compositions/README.md) | 6 | 0 | 6 |
| **Total** | **206** | **58** | **148** |
<!-- counts:end -->

**Implicit** components are value-driven: change a property and they animate.
**Explicit** components own a controller, ticker, route or scroll position and
manage its lifecycle for you.

Components in **Security** are visual feedback only. They authenticate nothing, and
they show success only when your code reports it. The same goes for **Publishing
and access**: nothing is unlocked, printed or activated before you say so.

## Performance

- Components repaint only themselves, and stop asking for frames once at rest.
- Motion graphics and shaders cost the most. Show one full-screen piece at a time,
  and pause it with `MotionScope` when it is out of sight.
- Load shaders before the first screen that uses them with
  `MotionShaders.precache`, or its first frames show the simpler fallback.
- Measure in profile mode on your slowest target device.
  [Frame times](doc/PERFORMANCE.md) from a desktop Mac show what is heavy.

## Accessibility

When the device asks for less motion, components go straight to their final state,
loops hold a still picture, and callbacks still fire. `MotionScope(reduceMotion:
true)` does the same for one part of an app. Controls carry semantic labels you can
translate through `semanticLabel`. Purely decorative pieces add nothing to the
semantics tree.

## Platforms

The package is plain Dart and fragment shaders, with no platform code.

| | Every demo played to the end for 0.5.0 |
| --- | --- |
| Android | Yes, on an Android 17 emulator |
| iOS | Yes, on an iPhone 17 Pro simulator with iOS 26.5 |
| Web | Yes, in Chrome 159. It also compiles to WebAssembly. |
| macOS | Builds. Motion graphics were run and measured for 0.4.0. |
| Windows, Linux | Not run yet. [Tell us](https://github.com/sabin-poudel-46/flutter-motion-studio/issues) how it goes. |

## Troubleshooting

| What you see | Why, and what to do |
| --- | --- |
| Colours ignore your theme, or `No Material widget found` | The app still uses `package:flutter/material.dart`. Migrate it to `material_ui`, as above. |
| `pumpAndSettle` times out in a widget test | Loops never settle. Pump a fixed time, or wrap the widget in `MotionScope(reduceMotion: true)`. |
| A shader piece looks simpler for a moment | Its shader was still loading. Call `MotionShaders.precache` first. |
| Nothing moves | The device or a `MotionScope` asks for reduced motion, or a scope is paused. |
| A scene change does nothing | Like `AnimatedSwitcher`, it needs a child with another key. |
| A map or web view is blank inside an effect | Platform views cannot be captured by `WaterRipple`, `CrtScreen` and similar effects. |

[Status and known limitations](doc/STATUS.md)

## Showcase

Browse, search, tune and copy code for all 206 components:

```bash
git clone https://github.com/sabin-poudel-46/flutter-motion-studio.git
cd flutter-motion-studio/example
flutter run
```

| | |
| --- | --- |
| ![Preview screen, light](doc/assets/screenshots/detail-light.png) | ![Preview screen, dark](doc/assets/screenshots/detail-dark.png) |

## Documentation

- [All components](doc/animations/README.md), with a page for each
- [Integration](doc/guides/integration.md): theming, state, playback, testing
- [Architecture](doc/guides/architecture.md): how it is built, and adding to it
- [Performance](doc/PERFORMANCE.md) and [status](doc/STATUS.md)

## Contribute

Bug reports and ideas are welcome in the
[issue tracker](https://github.com/sabin-poudel-46/flutter-motion-studio/issues). To change code, read
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). The showcase bundles Schibsted Grotesk, Literata and JetBrains
Mono under the SIL Open Font License; their licences are in `example/assets/fonts`.
