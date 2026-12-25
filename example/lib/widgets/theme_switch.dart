import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';

class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) => DayNightToggle(
    isNight: Theme.of(context).brightness == Brightness.dark,
    onChanged: (dark) => MotionStudioApp.setDark(context, dark: dark),
    width: 76,
  );
}
