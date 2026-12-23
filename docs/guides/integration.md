# Integration

## Theming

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

## Interruption

Values can change mid-animation. Springs continue from the current position and
velocity, and timelines continue from where they are. You do not need to disable
input while something moves.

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
- Measure in profile mode on a real device. Debug builds and simulators do not
  represent release performance.
