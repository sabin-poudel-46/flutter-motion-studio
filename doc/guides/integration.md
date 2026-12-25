# Integration

## Theming

The package uses [`material_ui`](https://pub.dev/packages/material_ui), the home
of Material since Flutter 3.47. Your app has to import it too: a `Theme` from the
old `package:flutter/material.dart` is another class, which components cannot see.
`dart fix --apply --code=migrate_design_widgets` moves an app over. See Flutter's
[migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui).

Components read `Theme.of(context).colorScheme` and expose every colour as an
optional parameter. With no colours set they follow your theme, including dark
mode. Text uses the ambient `DefaultTextStyle` and theme.

## State

Components hold animation state, never your data. You pass the current value and
receive changes:

```dart
LikeButton(
  liked: post.isLiked,
  onChanged: (liked) => context.read<PostCubit>().setLiked(liked),
)
```

This works the same with `setState`, Provider, Riverpod or Bloc. The exact
parameters of each component are on its [page](../animations/README.md).

## Waiting for a result

Components that show an outcome never assume one. Give them the state your
backend reported, not the tap that asked for it:

```dart
Future<void> _publish() async {
  await for (final sent in repository.publish(draft)) {
    if (!mounted) return;
    setState(() => _progress = sent); // 0 to 1
  }
}

PressReveal(
  progress: _progress,
  draft: DraftPage(draft),
  finished: CoverPage(draft),
  onDone: () => setState(() => _live = true),
)
```

The same holds for `UnlockText.unlocked`, `ReceiptPrint.printed`,
`MembershipCard.active`, `PlaneSend.sent` and `SaveIndicator.state`.

## A reading screen

`PageCurl` needs pages that already fit, so divide your text first, for example
with `TextPainter`. The rest are independent and can be combined:

```dart
Column(
  children: [
    Expanded(
      child: RibbonBookmark(
        marked: _saved.contains(_page),
        onChanged: (_) => _toggleBookmark(_page),
        child: PageCurl(
          itemCount: _pages.length,
          index: _page,
          onChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => PageText(_pages[i]),
        ),
      ),
    ),
    ChapterScrubber(
      chapters: _chapters,
      position: _page / (_pages.length - 1),
      onChanged: (p) =>
          setState(() => _page = (p * (_pages.length - 1)).round()),
    ),
  ],
)
```

## Interruption

Values can change mid-animation. Springs continue from the current position and
velocity, and timelines continue from where they are. You do not need to disable
input while something moves.

## Playback

Components own their controllers and dispose of them. To control playback from
outside, put a `MotionScope` around one component or a whole screen:

```dart
MotionScope(
  paused: !_visible,
  speed: 0.5,
  delay: const Duration(milliseconds: 300),
  child: const Daybreak(),
)
```

- `paused` holds everything still and asks for no frames. Resuming carries on
  from the same moment, unlike a bare `TickerMode`, where time passes unseen.
- `speed` can change at any time without a jump. Nested scopes multiply.
- `delay` holds the first frame when the scope appears.
- `reduceMotion` asks for less motion here. It never overrules someone who has
  asked for less on their device.

Routes, dialogs and sheets run on the navigator's clock, outside the scope they
are opened from. `FocusDial` and `VoiceRecorder` measure real time and ignore
`speed`. Flutter's own implicit widgets, which some components use for short
fades, follow `speed` but may have finished when a pause ends.

Your own widgets join in when they use `MotionTickers` as their ticker provider:

```dart
class _PulseState extends State<Pulse> with MotionTickers {
  late final _beat = AnimationController(vsync: this, duration: widget.period);
}
```

A few components accept a controller, because something outside has to start them
or share their contents or position: `ConfettiBurst`, `ElasticTabBar`,
`EffectPageView`, `ExpandingSearch`, `OtpInput`, `PasswordRevealField`,
`StackedScrollCards` and `TraceField`. A controller you create is yours to
dispose. Components never dispose one they were given.

## Reduced motion

When the platform asks for less motion (`MediaQuery.disableAnimations`),
components jump to their final state, loops hold a still frame, and callbacks
still fire. To force it for one part of the app:

```dart
MediaQuery(
  data: MediaQuery.of(context).copyWith(disableAnimations: true),
  child: const Checkout(),
)
```

## Motion graphics

They fill the box they are given, so put them in a sized box or behind your
content. Many take a `child`:

```dart
SilkGradient(
  colors: brandColors, // nine colours, row by row
  child: const SafeArea(child: SignInForm()),
)
```

Load shaders before the first screen that uses them, or its first frames show the
simpler picture:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MotionShaders.precache(['northern_lights', 'burn_through']);
  runApp(const App());
}
```

Scene changes work like `AnimatedSwitcher`: give the child another key.

```dart
BurnThrough(
  child: KeyedSubtree(key: ValueKey(_chapter), child: ChapterCover(_chapter)),
)
```

Compositions play once when they appear. Change `replay` to start again, and use
`onArrived` to move on:

```dart
TitleSequence(
  words: const ['Leave', 'the', 'path'],
  replay: _run,
  onArrived: _showMenu,
)
```

Effects on a child (`WaterRipple`, `CrtScreen`, `TideChange`) draw a picture of it.
The picture is taken once; set `live` or `moving` if the child animates. Platform
views, such as maps and web views, cannot be captured.

## Building your own

The helpers the components use are public:

```dart
SpringBuilder(
  value: _open ? 1 : 0,
  spring: MotionSprings.bouncy,
  builder: (context, t, child) => Transform.scale(scale: 0.8 + 0.2 * t, child: child),
  child: const Card(),
)
```

`t` can pass 1 while a spring overshoots. Clamp it before using it for opacity
or colour.

Call `Motion.report(widget.onDone)` from a status listener instead of calling
back directly. With reduced motion your animation can finish while the parent is
still building, and `report` waits until it is safe.

For a list of numbers, such as the heights in a chart, use `ValuesBuilder`. New
values start from wherever the old ones are:

```dart
ValuesBuilder(
  values: _heights,
  stagger: 0.3,
  builder: (context, heights) => CustomPaint(painter: BarsPainter(heights)),
)
```

## Testing screens that use them

Looping components (loaders, backgrounds, an online presence dot) never settle,
so `pumpAndSettle` times out. Pump a fixed duration, or test with reduced motion
on. Everything else stops asking for frames when it comes to rest.

## Performance

- Loops and particles paint inside their own `RepaintBoundary`.
- Avoid stacking several `GlassPanel`s: each one blurs what is behind it.
- Show one full-screen motion graphic at a time. [Performance](../PERFORMANCE.md)
  lists measured frame times.
- Measure in profile mode on a real device. Debug builds and simulators do not
  represent release performance.
