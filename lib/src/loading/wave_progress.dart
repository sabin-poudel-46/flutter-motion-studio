import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A vessel that fills with liquid as progress is made.
///
/// The surface grows choppier while the level is changing and calms when it
/// stops, so the user can feel whether anything is still happening.
class WaveProgress extends StatefulWidget {
  /// Creates a liquid progress indicator.
  const WaveProgress({
    super.key,
    required this.value,
    this.size = 180,
    this.color,
    this.backgroundColor,
    this.textStyle,
    this.period = const Duration(milliseconds: 2200),
    this.levelDuration = const Duration(milliseconds: 1200),
    this.curve = MotionCurves.move,
    this.showLabel = true,
  });

  /// Progress from 0 to 1.
  final double value;

  /// Diameter.
  final double size;

  /// Liquid colour. Defaults to primary.
  final Color? color;

  /// Vessel colour.
  final Color? backgroundColor;

  /// Style of the percentage.
  final TextStyle? textStyle;

  /// Time for a wave to cross.
  final Duration period;

  /// Time to reach a new level.
  final Duration levelDuration;

  /// Easing towards a new level.
  final Curve curve;

  /// Whether to show the percentage.
  final bool showLabel;

  @override
  State<WaveProgress> createState() => _WaveProgressState();
}

class _WaveProgressState extends State<WaveProgress> with MotionTickers {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: widget.period,
  );
  late final AnimationController _level = AnimationController(
    vsync: this,
    duration: widget.levelDuration,
  );
  late double _from = 0;
  bool _started = false;

  double get _shown =>
      _from +
      (widget.value.clamp(0, 1) - _from) * widget.curve.transform(_level.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.loop(context, _wave);
    if (!_started) {
      _started = true;
      Motion.play(context, _level);
    }
  }

  @override
  void didUpdateWidget(WaveProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from =
          _from +
          (oldWidget.value.clamp(0, 1) - _from) *
              oldWidget.curve.transform(_level.value);
      Motion.play(context, _level);
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    return Semantics(
      label: 'Progress',
      value: '${(widget.value * 100).round()}%',
      child: SizedBox.square(
        dimension: widget.size,
        child: ExcludeSemantics(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_wave, _level]),
              builder: (context, _) {
                final level = _shown;
                final churn = math.sin(_level.value * math.pi);
                Path surface(double shift, double amp) => _surface(
                  widget.size,
                  level,
                  _wave.value * math.pi * 2 + shift,
                  widget.size * (0.018 + 0.035 * churn) * amp,
                );
                final label = widget.showLabel
                    ? _Label('${(level * 100).round()}', widget)
                    : null;
                return ClipOval(
                  child: ColoredBox(
                    color:
                        widget.backgroundColor ?? color.withValues(alpha: 0.14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (label != null) label.tinted(color),
                        ClipPath(
                          clipper: _PathClipper(surface(math.pi * 0.8, 1.2)),
                          child: ColoredBox(
                            color: color.withValues(alpha: 0.35),
                          ),
                        ),
                        // The label is drawn twice; the second copy is clipped
                        // to the liquid so digits flip colour at the surface.
                        ClipPath(
                          clipper: _PathClipper(surface(0, 1)),
                          child: ColoredBox(
                            color: color,
                            child: label?.tinted(scheme.onPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static Path _surface(double size, double level, double phase, double amp) {
    // Sinks fully below at 0 and clears the rim at 1.
    final y = size * (1.05 - 1.1 * level);
    final path = Path()..moveTo(0, size);
    for (var i = 0; i <= 48; i++) {
      final x = size * i / 48;
      path.lineTo(x, y + amp * math.sin(i / 48 * math.pi * 2 + phase));
    }
    return path
      ..lineTo(size, size)
      ..close();
  }
}

class _Label {
  const _Label(this.text, this.config);

  final String text;
  final WaveProgress config;

  Widget tinted(Color color) => Center(
    child: Text(
      '$text%',
      style: TextStyle(
        fontSize: config.size * 0.22,
        letterSpacing: -1,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ).merge(config.textStyle).copyWith(color: color),
    ),
  );
}

class _PathClipper extends CustomClipper<Path> {
  _PathClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_PathClipper old) => true;
}
