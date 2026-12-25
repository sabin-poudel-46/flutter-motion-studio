import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A question whose answers turn into the result. Shares run up as the bars
/// grow, and new votes move everything along.
class PollBars extends StatelessWidget {
  /// Creates a poll.
  const PollBars({
    super.key,
    required this.options,
    required this.votes,
    required this.chosen,
    required this.onVote,
    this.showResults,
    this.height = 52,
    this.gap = 10,
    this.radius = 14,
    this.color,
    this.backgroundColor,
    this.duration = const Duration(milliseconds: 760),
    this.curve = MotionCurves.enter,
  });

  /// Answers.
  final List<String> options;

  /// Votes per answer, your own included.
  final List<int> votes;

  /// Your answer, or null.
  final int? chosen;

  /// Called with a tapped answer.
  final ValueChanged<int> onVote;

  /// Whether results are on show. Defaults to true once you have voted.
  final bool? showResults;

  /// Least height of an answer.
  final double height;

  /// Space between answers.
  final double gap;

  /// Corner radius.
  final double radius;

  /// Bar colour. Defaults to primary.
  final Color? color;

  /// Colour behind the bars.
  final Color? backgroundColor;

  /// Time for the bars to grow.
  final Duration duration;

  /// Easing of each bar.
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    assert(options.length == votes.length, 'Every option needs its votes');
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.primary;
    final show = showResults ?? chosen != null;
    final all = votes.fold(0, (a, b) => a + b);
    final most = votes.fold(0, math.max);
    return ValuesBuilder(
      values: [for (final v in votes) show && all > 0 ? v / all : 0],
      duration: Motion.duration(context, duration),
      curve: curve,
      stagger: 0.25,
      builder: (context, shares) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, option) in options.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
              child: Semantics(
                button: true,
                selected: i == chosen,
                label: show && all > 0
                    ? '$option, ${(votes[i] / all * 100).round()}%'
                    : option,
                excludeSemantics: true,
                onTap: () => onVote(i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onVote(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: CustomPaint(
                      painter: _BarPainter(
                        shares[i],
                        tint.withValues(
                          alpha: votes[i] == most && all > 0 ? 0.34 : 0.16,
                        ),
                        backgroundColor ?? scheme.surface,
                        radius,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: height),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  option,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: i == chosen
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                              SpringBuilder(
                                value: i == chosen ? 1 : 0,
                                spring: MotionSprings.bouncy,
                                builder: (context, t, _) => SizedBox(
                                  width: 24 * t.clamp(0, 1),
                                  child: t < 0.05
                                      ? null
                                      : Transform.scale(
                                          scale: t,
                                          child: Icon(
                                            Icons.check_rounded,
                                            size: 20,
                                            color: tint,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedOpacity(
                                opacity: show ? 1 : 0,
                                duration: Motion.duration(
                                  context,
                                  const Duration(milliseconds: 240),
                                ),
                                child: Text(
                                  '${(shares[i] * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.share, this.color, this.back, this.radius);
  final double share;
  final Color color;
  final Color back;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = back);
    if (share <= 0.001) return;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(0, 0, size.width * share.clamp(0, 1), size.height),
        topRight: Radius.circular(radius * 0.6),
        bottomRight: Radius.circular(radius * 0.6),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.share != share || old.color != color || old.back != back;
}
