import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../catalog/catalog.dart';
import '../catalog/properties.g.dart';
import '../catalog/property.dart';
import '../widgets/code_view.dart';
import '../widgets/knob_panel.dart';
import '../widgets/live_stage.dart';
import '../widgets/marks.dart';
import '../widgets/motion_stage.dart';
import '../widgets/spacing_chart.dart';
import '../widgets/theme_switch.dart';
import 'immersive_screen.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.entry});
  final MotionEntry entry;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final LiveStageController _stage = LiveStageController();
  Map<String, Object> _overrides = const {};
  late KnobValues _knobs = KnobValues(widget.entry.knobs);

  MotionEntry get _entry => widget.entry;

  @override
  void dispose() {
    _stage.dispose();
    super.dispose();
  }

  void _tune(String id, Object value) => setState(() {
    _overrides = {..._overrides, id: value};
    _knobs = KnobValues(_entry.knobs, _overrides);
  });

  void _reset() {
    setState(() {
      _overrides = const {};
      _knobs = KnobValues(_entry.knobs);
    });
    _stage
      ..setSpeed(1)
      ..reset();
  }

  Future<void> _fullScreen() async {
    _stage.reset();
    final speed = _stage.speed;
    final overrides = await Navigator.of(context).push(
      PageRouteBuilder<Map<String, Object>>(
        settings: RouteSettings(name: '/${_entry.id}/full'),
        transitionDuration: Motion.duration(
          context,
          const Duration(milliseconds: 320),
        ),
        pageBuilder: (_, _, _) =>
            ImmersiveScreen(entry: _entry, overrides: _overrides),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
    if (!mounted) return;
    _stage.setSpeed(speed);
    if (overrides == null) return;
    setState(() {
      _overrides = overrides;
      _knobs = KnobValues(_entry.knobs, overrides);
    });
  }

  void _go(int step) {
    final next = catalog[(catalog.indexOf(_entry) + step) % catalog.length];
    Navigator.of(context).pushReplacement(
      SharedAxisRoute<void>(
        settings: RouteSettings(name: '/${next.id}'),
        builder: (_) => DetailScreen(entry: next),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = LiveStage(entry: _entry, knobs: _knobs, controller: _stage);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 940;
            final gutter = wide ? 40.0 : 16.0;
            // The keyboard must not shrink the stage under the visitor's finger.
            final height =
                box.maxHeight + MediaQuery.viewInsetsOf(this.context).bottom;
            final maxStage = wide
                ? (height - 230).clamp(280.0, 560.0)
                : (height * 0.52).clamp(240.0, 520.0);
            final player = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxStage * stageSize.aspectRatio,
                  ),
                  child: stage,
                ),
                const SizedBox(height: 12),
                _Transport(
                  controller: _stage,
                  onReset: _reset,
                  onFullScreen: _entry.immersive ? _fullScreen : null,
                ),
                if (_entry.hint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _entry.hint!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            );

            return Column(
              children: [
                _TopBar(onStep: _go),
                Expanded(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 9,
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(gutter, 8, 0, 24),
                                child: player,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(56, 8, gutter, 64),
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 680,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _Title(_entry),
                                        ..._sections(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 48),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              player,
                              const SizedBox(height: 28),
                              _Title(_entry),
                              ..._sections(),
                            ],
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

  List<Widget> _sections() => [
    if (_entry.knobs.isNotEmpty)
      _Section(
        'Tune it',
        child: KnobPanel(
          knobs: _entry.knobs,
          overrides: _overrides,
          onChanged: _tune,
        ),
      ),
    _Section('Use it', child: CodeView(_entry.fullCode(_knobs))),
    if (_entry.curve != null)
      _Section(
        'Spacing',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 118,
              child: SpacingChart(
                curve: _entry.curve!,
                color: _entry.category.accent,
                autoplay: false,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${_entry.curveName}. Ticks are equal steps in time: where they bunch up, the movement is slow. Drag to scrub.',
            ),
          ],
        ),
      ),
    _Section(
      'How it works',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_entry.approach),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: TechniqueMark(_entry.technique),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${_entry.technique.label}. ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: _entry.technique.explanation),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Built with  ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: _entry.apis.join('   '),
                  style: const TextStyle(fontFamily: Fonts.code, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    _Section(
      'Properties',
      child: _Properties(componentProperties[_entry.component]!),
    ),
    _Section('Performance', child: Text(_entry.performance)),
    _Section('Accessibility', child: Text(_entry.accessibility)),
    _Section(
      'Dependencies',
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(
              text: 'Flutter only. To take just this one, copy these files:\n',
            ),
            TextSpan(
              text: componentFiles[_entry.component]!.join('\n'),
              style: const TextStyle(fontFamily: Fonts.code, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  ];
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onStep});
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Back to library',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const LineMorphIcon(glyph: LineGlyph.back),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'Previous animation',
          onPressed: () => onStep(-1),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        IconButton(
          tooltip: 'Next animation',
          onPressed: () => onStep(1),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
        const SizedBox(width: 8),
        const ThemeSwitch(),
      ],
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.entry);
  final MotionEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget fact(Widget? mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mark != null) ...[
          ExcludeSemantics(child: mark),
          const SizedBox(width: 7),
        ],
        Text(text, style: theme.textTheme.labelLarge),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            entry.name,
            style: theme.textTheme.displayLarge!.copyWith(fontSize: 38),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          entry.summary,
          style: theme.textTheme.bodyLarge!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            fact(TechniqueMark(entry.technique), entry.technique.label),
            fact(ComplexityMark(entry.complexity), entry.complexity.label),
            fact(
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: entry.category.accent,
                  shape: BoxShape.circle,
                ),
              ),
              entry.category.label,
            ),
          ],
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 36),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _Transport extends StatelessWidget {
  const _Transport({
    required this.controller,
    required this.onReset,
    this.onFullScreen,
  });
  final LiveStageController controller;
  final VoidCallback onReset;
  final VoidCallback? onFullScreen;

  static const _speeds = [1.0, 0.5, 0.25, 0.1];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final playing = controller.playback == Playback.playing;
      final scheme = Theme.of(context).colorScheme;
      final speed = controller.speed;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Reset to defaults',
            onPressed: onReset,
            icon: const Icon(Icons.settings_backup_restore_rounded),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Replay demo',
            onPressed: controller.replay,
            icon: const Icon(Icons.replay_rounded),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            tooltip: playing
                ? 'Pause'
                : controller.playback == Playback.paused
                ? 'Resume'
                : 'Play demo',
            style: IconButton.styleFrom(
              fixedSize: const Size(60, 60),
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            onPressed: controller.toggle,
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 30,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Semantics(
              label: 'Playback speed',
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSurface,
                  minimumSize: const Size(102, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => controller.setSpeed(
                  _speeds[(_speeds.indexOf(speed) + 1) % _speeds.length],
                ),
                child: Text(
                  speed == 1 ? 'Full speed' : '${_trim(speed)}× speed',
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
          if (onFullScreen != null)
            IconButton(
              tooltip: 'Full screen',
              onPressed: onFullScreen,
              icon: const Icon(Icons.open_in_full_rounded),
            ),
        ],
      );
    },
  );

  static String _trim(double v) =>
      v.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '');
}

class _Properties extends StatelessWidget {
  const _Properties(this.properties);
  final List<Property> properties;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const code = TextStyle(fontFamily: Fonts.code, fontSize: 13, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in properties.indexed) ...[
          if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: '  ${p.type}',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      if (p.isRequired)
                        const TextSpan(
                          text: '  required',
                          style: TextStyle(color: pencil),
                        ),
                    ],
                    style: code,
                  ),
                ),
                const SizedBox(height: 2),
                Text(p.description),
                if (p.defaultValue != null)
                  Text(
                    'Default ${p.defaultValue}',
                    style: code.copyWith(color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
