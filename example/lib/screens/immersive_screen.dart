import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../catalog/entry.dart';
import '../catalog/motion_script.dart';
import '../widgets/knob_panel.dart';
import '../widgets/live_stage.dart';

/// A motion graphic on the whole screen, at the size it would have in an app.
///
/// The controls step aside after a few seconds and return on a tap.
class ImmersiveScreen extends StatefulWidget {
  const ImmersiveScreen({
    super.key,
    required this.entry,
    this.overrides = const {},
  });

  final MotionEntry entry;

  /// Settings carried over from the preview screen.
  final Map<String, Object> overrides;

  @override
  State<ImmersiveScreen> createState() => _ImmersiveScreenState();
}

class _ImmersiveScreenState extends State<ImmersiveScreen> {
  final LiveStageController _stage = LiveStageController();
  late Map<String, Object> _overrides = widget.overrides;
  late KnobValues _knobs = KnobValues(widget.entry.knobs, _overrides);
  bool _controls = true;
  bool _tuning = false;
  Timer? _hide;

  static const _speeds = [1.0, 0.5, 0.25];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _later();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _stage.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _later() {
    _hide?.cancel();
    // With a screen reader or a switch, controls that vanish cannot be found.
    if (_tuning ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation) {
      return;
    }
    _hide = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _controls = false);
    });
  }

  void _show() {
    if (!_controls) setState(() => _controls = true);
    _later();
  }

  void _tune(String id, Object value) => setState(() {
    _overrides = {..._overrides, id: value};
    _knobs = KnobValues(widget.entry.knobs, _overrides);
  });

  void _reset() {
    setState(() {
      _overrides = const {};
      _knobs = KnobValues(widget.entry.knobs);
    });
    _stage
      ..setSpeed(1)
      ..reset();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Theme(
      data: showcaseTheme(Brightness.dark),
      child: Scaffold(
        backgroundColor: widget.entry.category.stage,
        body: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 700;
            return Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    // The demo's own touches do not call for controls.
                    onPointerUp: (e) {
                      if (e.pointer < MotionScript.firstPointer) _show();
                    },
                    child: LiveStage(
                      entry: widget.entry,
                      knobs: _knobs,
                      controller: _stage,
                      radius: 0,
                      size: box.biggest,
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: wide ? null : 16,
                  bottom: pad.bottom + 16,
                  width: wide ? 420 : null,
                  child: IgnorePointer(
                    ignoring: !_controls,
                    child: ExcludeSemantics(
                      excluding: !_controls,
                      child: AnimatedOpacity(
                        opacity: _controls ? 1 : 0,
                        duration: const Duration(milliseconds: 260),
                        child: Listener(
                          onPointerDown: (_) => _later(),
                          onPointerUp: (_) => _later(),
                          child: _bar(context, box.maxHeight),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, double height) => Material(
    color: const Color(0xE6181A20),
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_tuning && widget.entry.knobs.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.42),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: KnobPanel(
                knobs: widget.entry.knobs,
                overrides: _overrides,
                onChanged: _tune,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: ListenableBuilder(
            listenable: _stage,
            builder: (context, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Leave full screen',
                  onPressed: () => Navigator.of(context).pop(_overrides),
                  icon: const Icon(Icons.close_fullscreen_rounded),
                ),
                IconButton(
                  tooltip: 'Reset to defaults',
                  onPressed: _reset,
                  icon: const Icon(Icons.settings_backup_restore_rounded),
                ),
                IconButton(
                  tooltip: 'Replay demo',
                  onPressed: _stage.replay,
                  icon: const Icon(Icons.replay_rounded),
                ),
                IconButton(
                  tooltip: _stage.playback == Playback.playing
                      ? 'Pause'
                      : 'Play',
                  onPressed: _stage.toggle,
                  icon: Icon(
                    _stage.playback == Playback.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 30,
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(56, 48),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _stage.setSpeed(
                    _speeds[(_speeds.indexOf(_stage.speed) + 1) %
                        _speeds.length],
                  ),
                  child: Text(switch (_stage.speed) {
                    1 => '1×',
                    0.5 => '½×',
                    _ => '¼×',
                  }, semanticsLabel: 'Playback speed ${_stage.speed}'),
                ),
                if (widget.entry.knobs.isNotEmpty)
                  IconButton(
                    tooltip: _tuning ? 'Hide controls' : 'Tune it',
                    isSelected: _tuning,
                    onPressed: () {
                      setState(() => _tuning = !_tuning);
                      _later();
                    },
                    icon: const Icon(Icons.tune_rounded),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
