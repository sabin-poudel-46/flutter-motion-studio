# Examples

This folder holds the [showcase](https://github.com/sabin-poudel-46/flutter-motion-studio/tree/main/example), an app
with all 206 components, live controls and code to copy. A few of them in short:

## A control

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: SettingsPage()));

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: StretchToggle(
        value: _notifications,
        onChanged: (on) => setState(() => _notifications = on),
        semanticLabel: 'Notifications',
      ),
    ),
  );
}
```

## A list that arrives as you scroll

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

class Orders extends StatelessWidget {
  const Orders({super.key});

  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: 40,
    itemBuilder: (context, i) => RevealOnScroll(
      child: ListTile(title: Text('Order ${i + 1}')),
    ),
  );
}
```

## A celebration, with its controller

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

class Done extends StatefulWidget {
  const Done({super.key});

  @override
  State<Done> createState() => _DoneState();
}

class _DoneState extends State<Done> {
  final _confetti = ConfettiController();

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ConfettiBurst(
    controller: _confetti,
    child: FilledButton(
      onPressed: _confetti.fire,
      child: const Text('Finish'),
    ),
  );
}
```

## A moving background, held while it is covered

```dart
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.covered, required this.form});

  final bool covered;
  final Widget form;

  @override
  Widget build(BuildContext context) => MotionScope(
    paused: covered,
    child: SilkGradient(child: SafeArea(child: form)),
  );
}
```

Every component has [its own page](https://github.com/sabin-poudel-46/flutter-motion-studio/blob/main/doc/animations/README.md)
with a complete example.
