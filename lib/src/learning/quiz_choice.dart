import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Multiple-choice answers that react to being right or wrong.
class QuizChoices extends StatelessWidget {
  /// Creates a set of answers.
  const QuizChoices({
    super.key,
    required this.options,
    required this.correct,
    required this.chosen,
    required this.onChosen,
    this.spacing = 10,
    this.radius = 16,
    this.correctColor = const Color(0xFF14804A),
    this.wrongColor = const Color(0xFFC3313A),
    this.shake = 9,
    this.duration = const Duration(milliseconds: 620),
  });

  /// Answers in display order.
  final List<String> options;

  /// Index of the right answer.
  final int correct;

  /// Index of the learner's answer, or null while they think.
  final int? chosen;

  /// Called with an answer. Ignored once one has been chosen.
  final ValueChanged<int> onChosen;

  /// Space between answers.
  final double spacing;

  /// Corner radius.
  final double radius;

  /// Colour of the right answer.
  final Color correctColor;

  /// Colour of a wrong answer.
  final Color wrongColor;

  /// How far a wrong answer shakes.
  final double shake;

  /// Length of the reaction.
  final Duration duration;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, option) in options.indexed) ...[
        if (i > 0) SizedBox(height: spacing),
        _option(context, i, option),
      ],
    ],
  );

  Widget _option(BuildContext context, int i, String option) {
    final scheme = Theme.of(context).colorScheme;
    final answered = chosen != null;
    final right = i == correct;
    final mine = i == chosen;
    final marked = answered && (right || mine);
    final color = right ? correctColor : wrongColor;
    // After a mistake, the right answer waits until the mistake has registered.
    final late = right && !mine ? 0.45 : 0.0;
    return Semantics(
      button: !answered,
      label: option,
      value: marked ? (right ? 'Correct answer' : 'Wrong') : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: answered ? null : () => onChosen(i),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: answered ? 1 : 0),
          duration: Motion.duration(
            context,
            answered ? duration * (1 + late) : duration * 0.4,
          ),
          builder: (context, raw, _) {
            final t = ((raw - late / (1 + late)) * (1 + late)).clamp(0.0, 1.0);
            final fill = marked
                ? const Interval(0, 0.7, curve: MotionCurves.enter).transform(t)
                : 0.0;
            final sway = mine && !right
                ? math.sin(t * math.pi * 6) * (1 - t) * shake
                : 0.0;
            final hop = mine && right
                ? math.sin(const Interval(0, 0.6).transform(t) * math.pi) * 5
                : 0.0;
            final ink = Color.lerp(
              scheme.onSurface.withValues(
                alpha: answered && !marked ? 1 - 0.5 * raw : 1,
              ),
              Colors.white,
              (fill * 1.6 - 0.3).clamp(0, 1),
            )!;
            return Transform.translate(
              offset: Offset(sway, -hop),
              child: CustomPaint(
                painter: _FillPainter(
                  fill: fill,
                  color: color,
                  base: scheme.surface,
                  radius: radius,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            option,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ),
                        SizedBox.square(
                          dimension: 24,
                          child: CustomPaint(
                            painter: _MarkPainter(
                              marked
                                  ? const Interval(
                                      0.3,
                                      0.8,
                                      curve: Curves.easeOut,
                                    ).transform(t)
                                  : 0,
                              right: right,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Colour spreads from the side where the mark is drawn.
class _FillPainter extends CustomPainter {
  _FillPainter({
    required this.fill,
    required this.color,
    required this.base,
    required this.radius,
  });
  final double fill;
  final Color color;
  final Color base;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(math.min(radius, size.height / 2)),
    );
    canvas.drawRRect(box, Paint()..color = base);
    if (fill <= 0) return;
    if (fill >= 1) {
      canvas.drawRRect(box, Paint()..color = color);
      return;
    }
    canvas
      ..save()
      ..clipRRect(box)
      ..drawCircle(
        Offset(size.width - 28, size.height / 2),
        (size.width + 20) * fill,
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.fill != fill || old.color != color || old.base != base;
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, {required this.right});
  final double t;
  final bool right;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final u = size.shortestSide;
    final path = right
        ? (Path()
            ..moveTo(u * 0.16, u * 0.54)
            ..lineTo(u * 0.41, u * 0.77)
            ..lineTo(u * 0.86, u * 0.26))
        : (Path()
            ..moveTo(u * 0.22, u * 0.22)
            ..lineTo(u * 0.78, u * 0.78)
            ..moveTo(u * 0.78, u * 0.22)
            ..lineTo(u * 0.22, u * 0.78));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), pen);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t || old.right != right;
}
