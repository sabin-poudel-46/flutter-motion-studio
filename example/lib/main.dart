import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import 'app/theme.dart';
import 'screens/home_screen.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Schibsted Grotesk', 'SchibstedGrotesk'),
      ('JetBrains Mono', 'JetBrainsMono'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$file-OFL.txt'));
    }
  });
  runApp(const MotionStudioApp());
}

class MotionStudioApp extends StatefulWidget {
  const MotionStudioApp({super.key, this.initialMode = ThemeMode.system});

  final ThemeMode initialMode;

  /// Switches the whole app between light and dark.
  static void setDark(BuildContext context, {required bool dark}) => context
      .findAncestorStateOfType<_MotionStudioAppState>()
      ?._setMode(dark ? ThemeMode.dark : ThemeMode.light);

  @override
  State<MotionStudioApp> createState() => _MotionStudioAppState();
}

class _MotionStudioAppState extends State<MotionStudioApp> {
  late ThemeMode _mode = widget.initialMode;

  void _setMode(ThemeMode mode) => setState(() => _mode = mode);

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Flutter Motion Studio',
    debugShowCheckedModeBanner: false,
    theme: showcaseTheme(Brightness.light),
    darkTheme: showcaseTheme(Brightness.dark),
    themeMode: _mode,
    themeAnimationDuration: const Duration(milliseconds: 500),
    themeAnimationCurve: MotionCurves.move,
    home: const HomeScreen(),
  );
}
