# Flutter Motion Studio

77 configurable Flutter animations with no third-party dependencies, and a
showcase app to play them, slow them down, tune them and copy the code.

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
| **Total** | **77** | **24** | **53** |
<!-- counts:end -->

**Implicit** components are value-driven: change a property and they animate.
**Explicit** components own a controller, ticker, route or scroll position and
manage its lifecycle for you.

## Gallery

A selection. Every component has its own GIF and page in the
**[full catalogue](docs/animations/README.md)**.

<!-- gallery:start -->
<table>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/authentication/signup-transition.md"><img src="docs/assets/animations/authentication/signup-transition.gif" alt="Login to sign-up morph"></a><br><b>Login to sign-up morph</b> · Authentication<br><code>AuthModeMorph</code></td>
    <td width="50%" valign="top"><a href="docs/animations/authentication/otp-input.md"><img src="docs/assets/animations/authentication/otp-input.gif" alt="One-time code input"></a><br><b>One-time code input</b> · Authentication<br><code>OtpInput</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/profile/achievement-unlock.md"><img src="docs/assets/animations/profile/achievement-unlock.gif" alt="Achievement unlock"></a><br><b>Achievement unlock</b> · Profile<br><code>AchievementBadge</code></td>
    <td width="50%" valign="top"><a href="docs/animations/profile/statistics-counter.md"><img src="docs/assets/animations/profile/statistics-counter.gif" alt="Rolling counter"></a><br><b>Rolling counter</b> · Profile<br><code>RollingCounter</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/navigation/floating-dock.md"><img src="docs/assets/animations/navigation/floating-dock.gif" alt="Floating dock"></a><br><b>Floating dock</b> · Navigation<br><code>FloatingDock</code></td>
    <td width="50%" valign="top"><a href="docs/animations/navigation/arc-hero.md"><img src="docs/assets/animations/navigation/arc-hero.gif" alt="Arc hero"></a><br><b>Arc hero</b> · Navigation<br><code>ArcHero</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/settings/day-night-toggle.md"><img src="docs/assets/animations/settings/day-night-toggle.gif" alt="Day and night toggle"></a><br><b>Day and night toggle</b> · Settings and UI<br><code>DayNightToggle</code></td>
    <td width="50%" valign="top"><a href="docs/animations/settings/balloon-slider.md"><img src="docs/assets/animations/settings/balloon-slider.gif" alt="Balloon slider"></a><br><b>Balloon slider</b> · Settings and UI<br><code>BalloonSlider</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/loading/liquid-pull-to-refresh.md"><img src="docs/assets/animations/loading/liquid-pull-to-refresh.gif" alt="Liquid pull to refresh"></a><br><b>Liquid pull to refresh</b> · Loading<br><code>LiquidRefresh</code></td>
    <td width="50%" valign="top"><a href="docs/animations/loading/wave-progress.md"><img src="docs/assets/animations/loading/wave-progress.gif" alt="Wave progress"></a><br><b>Wave progress</b> · Loading<br><code>WaveProgress</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/microinteractions/like-button.md"><img src="docs/assets/animations/microinteractions/like-button.gif" alt="Like button"></a><br><b>Like button</b> · Microinteractions<br><code>LikeButton</code></td>
    <td width="50%" valign="top"><a href="docs/animations/microinteractions/loading-to-success.md"><img src="docs/assets/animations/microinteractions/loading-to-success.gif" alt="Status button"></a><br><b>Status button</b> · Microinteractions<br><code>StatusButton</code></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="docs/animations/advanced/flip-card.md"><img src="docs/assets/animations/advanced/flip-card.gif" alt="3D flip card"></a><br><b>3D flip card</b> · Creative<br><code>FlipCard</code></td>
    <td width="50%" valign="top"><a href="docs/animations/advanced/shape-morph.md"><img src="docs/assets/animations/advanced/shape-morph.gif" alt="Shape morph"></a><br><b>Shape morph</b> · Creative<br><code>ShapeMorph</code></td>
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

To take a single component instead, copy its file and
[`lib/src/core/motion.dart`](lib/src/core/motion.dart). No component imports
another.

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

Search by name, use or Flutter API. Filter by category, complexity and
technique. Open a component to pause it, play it at a tenth of its speed, change
its properties and copy code that matches what you see.

| | |
| --- | --- |
| ![Preview screen, light](docs/assets/screenshots/detail-light.png) | ![Preview screen, dark](docs/assets/screenshots/detail-dark.png) |

<p>
  <img src="docs/assets/screenshots/phone-home.png" width="24%" alt="Library on a phone">
  <img src="docs/assets/screenshots/phone-library.png" width="24%" alt="Browsing on a phone">
  <img src="docs/assets/screenshots/phone-detail.png" width="24%" alt="Preview on a phone">
  <img src="docs/assets/screenshots/phone-code.png" width="24%" alt="Code sample on a phone">
</p>

## Documentation

- [All animations](docs/animations/README.md), with a page for each
- [Integration](docs/guides/integration.md)
- [Architecture](docs/guides/architecture.md)
- [Recording the GIFs](docs/guides/recording.md)
- [Status and known limitations](docs/STATUS.md)

## Develop

```bash
flutter analyze            # package and example
flutter test               # component behaviour

cd example
flutter test               # every component through the full matrix
flutter test integration_test -d <device>
```

## License

[MIT](LICENSE). The showcase bundles Schibsted Grotesk and JetBrains Mono under
the SIL Open Font License; their licences are in `example/assets/fonts`.
