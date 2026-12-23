# Flutter Motion Studio

206 configurable Flutter animations in 41 categories: interface motion from
sign-in to charts, chat and reading, and motion graphics from liquid metal to
complete scenes. No third-party dependencies, and a showcase app to play them,
slow them down, tune them and copy the code.

![The showcase library](docs/assets/screenshots/home-light.png)

Every component is a plain Flutter widget or route. Each one handles its own
controllers, accepts interruption at any moment, respects the system's
reduce-motion setting, and works in light and dark themes.

<!-- counts:start -->
| Category | Components | Implicit ◇ | Explicit ◆ |
| --- | --: | --: | --: |
| [Authentication](docs/animations/authentication/README.md) | 12 | 3 | 9 |
| [Profile](docs/animations/profile/README.md) | 11 | 5 | 6 |
| [Navigation](docs/animations/navigation/README.md) | 12 | 2 | 10 |
| [Settings and UI](docs/animations/settings/README.md) | 14 | 5 | 9 |
| [Loading](docs/animations/loading/README.md) | 5 | 0 | 5 |
| [Microinteractions](docs/animations/microinteractions/README.md) | 10 | 5 | 5 |
| [Creative](docs/animations/advanced/README.md) | 13 | 4 | 9 |
| [Shopping](docs/animations/commerce/README.md) | 5 | 2 | 3 |
| [Finance](docs/animations/finance/README.md) | 5 | 2 | 3 |
| [Maps and travel](docs/animations/travel/README.md) | 5 | 3 | 2 |
| [Messaging](docs/animations/messaging/README.md) | 5 | 0 | 5 |
| [Audio and media](docs/animations/media/README.md) | 4 | 2 | 2 |
| [Charts](docs/animations/charts/README.md) | 5 | 3 | 2 |
| [Learning](docs/animations/learning/README.md) | 4 | 2 | 2 |
| [Wellness](docs/animations/wellness/README.md) | 3 | 0 | 3 |
| [Weather](docs/animations/weather/README.md) | 3 | 1 | 2 |
| [Productivity](docs/animations/productivity/README.md) | 4 | 0 | 4 |
| [Games](docs/animations/gaming/README.md) | 4 | 0 | 4 |
| [Security](docs/animations/security/README.md) | 4 | 0 | 4 |
| [AI assistants](docs/animations/assistant/README.md) | 3 | 0 | 3 |
| [Smart home](docs/animations/home/README.md) | 3 | 2 | 1 |
| [Reading](docs/animations/reading/README.md) | 6 | 1 | 5 |
| [Discovery](docs/animations/discovery/README.md) | 2 | 1 | 1 |
| [Writing](docs/animations/writing/README.md) | 5 | 2 | 3 |
| [Collections](docs/animations/collections/README.md) | 4 | 2 | 2 |
| [Community](docs/animations/community/README.md) | 4 | 4 | 0 |
| [Goals and habits](docs/animations/achievements/README.md) | 2 | 0 | 2 |
| [Publishing and access](docs/animations/publishing/README.md) | 4 | 3 | 1 |
| [Notices](docs/animations/feedback/README.md) | 3 | 1 | 2 |
| [Paper and ink](docs/animations/paper/README.md) | 4 | 3 | 1 |
| [Generative art](docs/animations/generative/README.md) | 3 | 0 | 3 |
| [Fluid and ripples](docs/animations/fluid/README.md) | 3 | 0 | 3 |
| [Particles](docs/animations/particles/README.md) | 4 | 0 | 4 |
| [Cinematic backdrops](docs/animations/backdrops/README.md) | 3 | 0 | 3 |
| [Depth and 3D](docs/animations/dimension/README.md) | 3 | 0 | 3 |
| [Kinetic type](docs/animations/kinetic/README.md) | 3 | 0 | 3 |
| [Light and energy](docs/animations/light/README.md) | 3 | 0 | 3 |
| [Touch art](docs/animations/touch/README.md) | 3 | 0 | 3 |
| [Scene changes](docs/animations/scenes/README.md) | 3 | 0 | 3 |
| [Screen and optics](docs/animations/digital/README.md) | 4 | 0 | 4 |
| [Compositions](docs/animations/compositions/README.md) | 6 | 0 | 6 |
| **Total** | **206** | **58** | **148** |
<!-- counts:end -->

**Implicit** components are value-driven: change a property and they animate.
**Explicit** components own a controller, ticker, route or scroll position and
manage its lifecycle for you.

Components in **Security** are visual feedback only. They authenticate nothing, and
they show success only when your code reports it. The same goes for **Publishing
and access**: nothing is unlocked, printed or activated before you say so.

## Motion graphics

38 pieces to look at and play with: generative art, fluids, particles, backdrops,
real 3D geometry, moving type, light, touch, scene changes and optical effects.
Six of them are complete [compositions](docs/animations/compositions/README.md)
with a beginning, a middle and an end.

<!-- art:start -->
<table>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/compositions/daybreak.md"><img src="docs/assets/animations/compositions/daybreak.gif" alt="Daybreak"></a><br><b>Daybreak</b> · Compositions<br><code>Daybreak</code></td>
    <td width="50%" valign="top"><a href="docs/animations/compositions/tide-change.md"><img src="docs/assets/animations/compositions/tide-change.gif" alt="Sea change"></a><br><b>Sea change</b> · Compositions<br><code>TideChange</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/scenes/burn-through.md"><img src="docs/assets/animations/scenes/burn-through.gif" alt="Burn through"></a><br><b>Burn through</b> · Scene changes<br><code>BurnThrough</code></td>
    <td width="50%" valign="top"><a href="docs/animations/compositions/title-sequence.md"><img src="docs/assets/animations/compositions/title-sequence.gif" alt="Title sequence"></a><br><b>Title sequence</b> · Compositions<br><code>TitleSequence</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/dimension/knot-ribbon.md"><img src="docs/assets/animations/dimension/knot-ribbon.gif" alt="Knot"></a><br><b>Knot</b> · Depth and 3D<br><code>KnotRibbon</code></td>
    <td width="50%" valign="top"><a href="docs/animations/backdrops/northern-lights.md"><img src="docs/assets/animations/backdrops/northern-lights.gif" alt="Northern lights"></a><br><b>Northern lights</b> · Cinematic backdrops<br><code>NorthernLights</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/light/plasma-globe.md"><img src="docs/assets/animations/light/plasma-globe.gif" alt="Plasma globe"></a><br><b>Plasma globe</b> · Light and energy<br><code>PlasmaGlobe</code></td>
    <td width="50%" valign="top"><a href="docs/animations/kinetic/sliced-text.md"><img src="docs/assets/animations/kinetic/sliced-text.gif" alt="Sliced headline"></a><br><b>Sliced headline</b> · Kinetic type<br><code>SlicedText</code></td>
  </tr>
</table>
<!-- art:end -->

They draw with `CustomPainter`, meshes and 13 small fragment shaders. Where
shaders cannot run, each shows a simpler picture instead. Colours, speed and
strength are parameters. [Measured frame times](docs/PERFORMANCE.md) are listed
for 31 of them.

## Gallery

A selection. Every component has its own GIF and page in the
**[full catalogue](docs/animations/README.md)**.

<!-- gallery:start -->
<table>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/reading/page-curl.md"><img src="docs/assets/animations/reading/page-curl.gif" alt="Page curl"></a><br><b>Page curl</b> · Reading<br><code>PageCurl</code></td>
    <td width="50%" valign="top"><a href="docs/animations/collections/book-shelf.md"><img src="docs/assets/animations/collections/book-shelf.gif" alt="Book shelf"></a><br><b>Book shelf</b> · Collections<br><code>BookShelf</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/discovery/topic-bubbles.md"><img src="docs/assets/animations/discovery/topic-bubbles.gif" alt="Topic bubbles"></a><br><b>Topic bubbles</b> · Discovery<br><code>TopicBubbles</code></td>
    <td width="50%" valign="top"><a href="docs/animations/paper/wax-seal.md"><img src="docs/assets/animations/paper/wax-seal.gif" alt="Wax seal"></a><br><b>Wax seal</b> · Paper and ink<br><code>WaxSeal</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/authentication/signup-transition.md"><img src="docs/assets/animations/authentication/signup-transition.gif" alt="Login to sign-up morph"></a><br><b>Login to sign-up morph</b> · Authentication<br><code>AuthModeMorph</code></td>
    <td width="50%" valign="top"><a href="docs/animations/settings/day-night-toggle.md"><img src="docs/assets/animations/settings/day-night-toggle.gif" alt="Day and night toggle"></a><br><b>Day and night toggle</b> · Settings and UI<br><code>DayNightToggle</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/gaming/treasure-chest.md"><img src="docs/assets/animations/gaming/treasure-chest.gif" alt="Treasure chest"></a><br><b>Treasure chest</b> · Games<br><code>TreasureChest</code></td>
    <td width="50%" valign="top"><a href="docs/animations/charts/morph-chart.md"><img src="docs/assets/animations/charts/morph-chart.gif" alt="Bars to line"></a><br><b>Bars to line</b> · Charts<br><code>MorphChart</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/commerce/cart-flight.md"><img src="docs/assets/animations/commerce/cart-flight.gif" alt="Cart flight"></a><br><b>Cart flight</b> · Shopping<br><code>CartFlight</code></td>
    <td width="50%" valign="top"><a href="docs/animations/finance/wallet-stack.md"><img src="docs/assets/animations/finance/wallet-stack.gif" alt="Wallet stack"></a><br><b>Wallet stack</b> · Finance<br><code>WalletStack</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/travel/split-flap.md"><img src="docs/assets/animations/travel/split-flap.gif" alt="Split-flap board"></a><br><b>Split-flap board</b> · Maps and travel<br><code>SplitFlap</code></td>
    <td width="50%" valign="top"><a href="docs/animations/security/padlock-morph.md"><img src="docs/assets/animations/security/padlock-morph.gif" alt="Padlock"></a><br><b>Padlock</b> · Security<br><code>PadlockMorph</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/messaging/reaction-picker.md"><img src="docs/assets/animations/messaging/reaction-picker.gif" alt="Reaction picker"></a><br><b>Reaction picker</b> · Messaging<br><code>ReactionPicker</code></td>
    <td width="50%" valign="top"><a href="docs/animations/media/vinyl-player.md"><img src="docs/assets/animations/media/vinyl-player.gif" alt="Vinyl player"></a><br><b>Vinyl player</b> · Audio and media<br><code>VinylPlayer</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/productivity/folding-calendar.md"><img src="docs/assets/animations/productivity/folding-calendar.gif" alt="Folding calendar"></a><br><b>Folding calendar</b> · Productivity<br><code>FoldingCalendar</code></td>
    <td width="50%" valign="top"><a href="docs/animations/learning/stroke-guide.md"><img src="docs/assets/animations/learning/stroke-guide.gif" alt="Stroke guide"></a><br><b>Stroke guide</b> · Learning<br><code>StrokeGuide</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/wellness/water-fill.md"><img src="docs/assets/animations/wellness/water-fill.gif" alt="Water fill"></a><br><b>Water fill</b> · Wellness<br><code>WaterFill</code></td>
    <td width="50%" valign="top"><a href="docs/animations/home/thermostat-dial.md"><img src="docs/assets/animations/home/thermostat-dial.gif" alt="Thermostat dial"></a><br><b>Thermostat dial</b> · Smart home<br><code>ThermostatDial</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/profile/achievement-unlock.md"><img src="docs/assets/animations/profile/achievement-unlock.gif" alt="Achievement unlock"></a><br><b>Achievement unlock</b> · Profile<br><code>AchievementBadge</code></td>
    <td width="50%" valign="top"><a href="docs/animations/navigation/floating-dock.md"><img src="docs/assets/animations/navigation/floating-dock.gif" alt="Floating dock"></a><br><b>Floating dock</b> · Navigation<br><code>FloatingDock</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/loading/liquid-pull-to-refresh.md"><img src="docs/assets/animations/loading/liquid-pull-to-refresh.gif" alt="Liquid pull to refresh"></a><br><b>Liquid pull to refresh</b> · Loading<br><code>LiquidRefresh</code></td>
    <td width="50%" valign="top"><a href="docs/animations/microinteractions/like-button.md"><img src="docs/assets/animations/microinteractions/like-button.gif" alt="Like button"></a><br><b>Like button</b> · Microinteractions<br><code>LikeButton</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/microinteractions/loading-to-success.md"><img src="docs/assets/animations/microinteractions/loading-to-success.gif" alt="Status button"></a><br><b>Status button</b> · Microinteractions<br><code>StatusButton</code></td>
    <td width="50%" valign="top"><a href="docs/animations/advanced/flip-card.md"><img src="docs/assets/animations/advanced/flip-card.gif" alt="3D flip card"></a><br><b>3D flip card</b> · Creative<br><code>FlipCard</code></td>
  </tr>
</table>
<!-- gallery:end -->

## Install

The package is not on pub.dev yet. Add it from GitHub:

```yaml
dependencies:
  flutter_motion_studio:
    git:
      url: https://github.com/sabin-poudel-46/flutter-motion-studio.git
      ref: main
```

Requires Flutter 3.44 or later.

To take a single component instead, copy the files listed on its page: its own,
the parts of [`lib/src/core`](lib/src/core) it uses, and its shader if it has one.
Only compositions import other components.

## Use

An implicit component animates whenever its value changes:

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';

StretchToggle(
  value: _notifications,
  onChanged: (on) => setState(() => _notifications = on),
  semanticLabel: 'Notifications',
)
```

An explicit one runs a timeline, and tells you when it matters:

```dart
VerificationIndicator(
  phase: _phase, // loading, then success or failure
  onResolved: _continue,
)
```

Routes are pushed like any other and return their result:

```dart
final saved = await Navigator.of(context).push(
  SharedAxisRoute<bool>(builder: (_) => const EditScreen()),
);
```

See [Integration](docs/guides/integration.md) for theming, state management,
reduced motion and testing.

## Run the showcase

```bash
git clone https://github.com/sabin-poudel-46/flutter-motion-studio.git
cd flutter-motion-studio/example
flutter run
```

Search by name, use or Flutter API, or open the category browser. Filter by
complexity and technique. Open a component to pause it, play it at a tenth of its speed, change
its properties and copy code that matches what you see. Motion graphics also open
full screen, with controls that step aside.

| | |
| --- | --- |
| ![Preview screen, light](docs/assets/screenshots/detail-light.png) | ![Preview screen, dark](docs/assets/screenshots/detail-dark.png) |

<p>
  <img src="docs/assets/screenshots/phone-art.png" width="24%" alt="Motion graphics on a phone">
  <img src="docs/assets/screenshots/phone-full-screen.png" width="24%" alt="Full-screen preview on a phone">
  <img src="docs/assets/screenshots/phone-full-screen-tuning.png" width="24%" alt="Tuning a full-screen preview">
  <img src="docs/assets/screenshots/phone-home.png" width="24%" alt="Library on a phone">
  <img src="docs/assets/screenshots/phone-categories.png" width="24%" alt="Choosing a category on a phone">
  <img src="docs/assets/screenshots/phone-detail.png" width="24%" alt="Preview on a phone">
  <img src="docs/assets/screenshots/phone-code.png" width="24%" alt="Code sample on a phone">
</p>

## Documentation

- [All animations](docs/animations/README.md), with a page for each
- [Integration](docs/guides/integration.md)
- [Architecture](docs/guides/architecture.md)
- [Recording the GIFs](docs/guides/recording.md)
- [Performance](docs/PERFORMANCE.md), with measured frame times
- [Status and known limitations](docs/STATUS.md)

## Develop

```bash
flutter analyze            # package and example
flutter test               # component behaviour

cd example
flutter test               # every component through the full matrix
flutter test integration_test -d <device>
flutter run --profile -d <device> -t tool/profile.dart   # frame times
```

## License

[MIT](LICENSE). The showcase bundles Schibsted Grotesk, Literata and JetBrains
Mono under the SIL Open Font License; their licences are in `example/assets/fonts`.
