import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Progress bar with a travelling label and a current running through it.
class FlowProgressBar extends StatefulWidget {
  /// Creates a progress bar.
  const FlowProgressBar({
    super.key,
    required this.value,
    this.height = 14,
    this.color,
    this.completeColor = const Color(0xFF1C9A62),
    this.trackColor,
    this.showLabel = true,
    this.duration = const Duration(milliseconds: 700),
    this.curve = MotionCurves.move,
    this.flowPeriod = const Duration(milliseconds: 1100),
    this.semanticLabel = 'Progress',
  });

  /// Progress from 0 to 1.
  final double value;

  /// Bar thickness.
  final double height;

  /// Fill colour. Defaults to primary.
  final Color? color;

  /// Fill colour at 100%.
  final Color completeColor;

  /// Track colour.
  final Color? trackColor;

  /// Whether to show the travelling label.
  final bool showLabel;

  /// Time to reach a new value.
  final Duration duration;

  /// Easing towards a new value.
  final Curve curve;

  /// Time for the stripes to advance by one.
  final Duration flowPeriod;

  /// Accessibility label.
  final String semanticLabel;

  @override
  State<FlowProgressBar> createState() => _FlowProgressBarState();
}

class _FlowProgressBarState extends State<FlowProgressBar> with MotionTickers {
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: widget.flowPeriod,
  );

  bool get _done => widget.value > 0.999;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_done) Motion.loop(context, _flow);
  }

  @override
  void didUpdateWidget(FlowProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _done ? _flow.stop() : Motion.loop(context, _flow);
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = _done ? widget.completeColor : widget.color ?? scheme.primary;
    final time = Motion.duration(context, widget.duration);
    return Semantics(
      label: widget.semanticLabel,
      value: '${(widget.value.clamp(0, 1) * 100).round()}%',
      excludeSemantics: true,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: fill),
        duration: time,
        builder: (context, color, _) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: widget.value.clamp(0, 1)),
          duration: time,
          curve: widget.curve,
          builder: (context, t, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showLabel)
                Align(
                  alignment: Alignment(-1 + 2 * t, 0),
                  child: _Bubble(
                    text: '${(t.clamp(0, 1) * 100).round()}%',
                    color: color!,
                    done: _done && t > 0.995,
                  ),
                ),
              if (widget.showLabel) const SizedBox(height: 4),
              RepaintBoundary(
                child: CustomPaint(
                  size: Size.fromHeight(widget.height),
                  painter: _FlowPainter(
                    _flow,
                    t,
                    color!,
                    widget.trackColor ??
                        scheme.onSurface.withValues(alpha: 0.1),
                    _done,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.color, required this.done});

  final String text;
  final Color color;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SpringBuilder(
          value: done ? 1 : 0,
          spring: MotionSprings.bouncy,
          builder: (context, t, child) => ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: t.clamp(0, 1),
              child: Transform.scale(scale: math.max(0, t), child: child),
            ),
          ),
          child: const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Icon(Icons.check_rounded, size: 16, color: Colors.white),
          ),
        ),
        Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _FlowPainter extends CustomPainter {
  _FlowPainter(this.flow, this.t, this.color, this.track, this.done)
    : super(repaint: flow);

  final Animation<double> flow;
  final double t;
  final Color color;
  final Color track;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    if (t <= 0) return;
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, math.max(size.height, size.width * t), size.height),
      r,
    );
    canvas.drawRRect(bar, Paint()..color = color);
    if (done) return;
    canvas
      ..save()
      ..clipRRect(bar);
    final gap = size.height * 1.9;
    final stripe = Paint()..color = const Color(0x33FFFFFF);
    for (var x = -gap * 2 + gap * flow.value; x < bar.right; x += gap) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + size.height * 0.8, 0)
          ..lineTo(x + size.height * 0.8 + gap * 0.45, 0)
          ..lineTo(x + gap * 0.45, size.height)
          ..close(),
        stripe,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.t != t ||
      old.color != color ||
      old.track != track ||
      old.done != done;
}
