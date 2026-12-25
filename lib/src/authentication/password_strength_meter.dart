import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One requirement evaluated by [PasswordStrengthMeter].
class PasswordRule {
  /// Creates a rule with a visible [label] and a [test].
  const PasswordRule(this.label, this.test);

  /// Text shown next to the tick.
  final String label;

  /// Returns true when the password satisfies the rule.
  final bool Function(String password) test;

  /// Length, mixed case, digit and symbol.
  static final List<PasswordRule> defaults = [
    PasswordRule('8 or more characters', (p) => p.length >= 8),
    PasswordRule(
      'Upper and lower case',
      (p) => p.contains(RegExp('[a-z]')) && p.contains(RegExp('[A-Z]')),
    ),
    PasswordRule('A number', (p) => p.contains(RegExp('[0-9]'))),
    PasswordRule('A symbol', (p) => p.contains(RegExp('[^A-Za-z0-9]'))),
  ];
}

/// Segmented strength bar with a live checklist.
class PasswordStrengthMeter extends StatelessWidget {
  /// Creates a meter for [password].
  PasswordStrengthMeter({
    super.key,
    required this.password,
    List<PasswordRule>? rules,
    this.colors = const [
      Color(0xFFE5484D),
      Color(0xFFF08A24),
      Color(0xFFE2B203),
      Color(0xFF1C9A62),
    ],
    this.labels = const ['Too weak', 'Weak', 'Almost there', 'Strong'],
    this.duration = const Duration(milliseconds: 420),
    this.barHeight = 6,
    this.showRules = true,
  }) : rules = rules ?? PasswordRule.defaults,
       assert(colors.isNotEmpty && labels.length == colors.length);

  /// The text to score.
  final String password;

  /// Requirements, one bar segment each.
  final List<PasswordRule> rules;

  /// Bar colours from weakest to strongest.
  final List<Color> colors;

  /// Verdicts from weakest to strongest. Same length as [colors].
  final List<String> labels;

  /// Time for a segment to fill.
  final Duration duration;

  /// Thickness of the bar.
  final double barHeight;

  /// Whether to show the checklist under the bar.
  final bool showRules;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final passed = rules.where((r) => r.test(password)).length;
    final level = passed == 0
        ? 0
        : ((passed / rules.length) * colors.length).ceil() - 1;
    final color = colors[level];
    final verdict = password.isEmpty ? '' : labels[level];
    final time = Motion.duration(context, duration);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Password strength',
          value: verdict,
          liveRegion: true,
          child: Row(
            children: [
              for (var i = 0; i < rules.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: i < passed ? 1 : 0),
                    duration: time * (1 + i * 0.12),
                    curve: MotionCurves.enter,
                    builder: (context, t, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(barHeight),
                      child: Container(
                        height: barHeight,
                        color: scheme.onSurface.withValues(alpha: 0.1),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: t,
                          child: AnimatedContainer(
                            duration: time,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(barHeight),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(96),
                child: AnimatedSwitcher(
                  duration: time,
                  switchInCurve: MotionCurves.enter,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerRight,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.6),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(
                    verdict,
                    key: ValueKey(verdict),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showRules) ...[
          const SizedBox(height: 14),
          for (final rule in rules)
            _RuleRow(
              label: rule.label,
              passed: rule.test(password),
              color: colors.last,
              duration: time,
            ),
        ],
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.label,
    required this.passed,
    required this.color,
    required this.duration,
  });

  final String label;
  final bool passed;
  final Color color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      checked: passed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SpringBuilder(
              value: passed ? 1 : 0,
              spring: MotionSprings.bouncy,
              builder: (context, t, _) => Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.outlineVariant, width: 1.5),
                ),
                child: Transform.scale(
                  scale: t.clamp(0, 1.4) * 1.12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: duration,
                style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 14,
                  color: passed ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
                child: Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
