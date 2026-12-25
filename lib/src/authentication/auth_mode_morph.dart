import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Which form [AuthModeMorph] is showing.
enum AuthMode {
  /// Existing account.
  signIn,

  /// New account.
  signUp,
}

/// One form that reshapes itself between sign-in and sign-up.
///
/// Fields common to both modes never leave the screen, so anything the user
/// already typed survives the switch.
class AuthModeMorph extends StatelessWidget {
  /// Creates a morphing authentication form.
  const AuthModeMorph({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.sharedFields,
    this.signUpLeading = const [],
    this.signUpTrailing = const [],
    this.signInLabel = 'Sign in',
    this.signUpLabel = 'Create account',
    this.onSubmit,
    this.duration = const Duration(milliseconds: 520),
    this.curve = MotionCurves.move,
    this.accentColor,
    this.spacing = 12,
  });

  /// The active mode.
  final AuthMode mode;

  /// Called when the user picks the other mode.
  final ValueChanged<AuthMode> onModeChanged;

  /// Fields present in both modes.
  final List<Widget> sharedFields;

  /// Sign-up fields that unfold above the shared ones.
  final List<Widget> signUpLeading;

  /// Sign-up fields that unfold below the shared ones.
  final List<Widget> signUpTrailing;

  /// Label for the sign-in tab and button.
  final String signInLabel;

  /// Label for the sign-up tab and button.
  final String signUpLabel;

  /// Called when the submit button is pressed.
  final VoidCallback? onSubmit;

  /// Length of the morph.
  final Duration duration;

  /// Easing of the morph.
  final Curve curve;

  /// Button colour. Defaults to the theme's primary colour.
  final Color? accentColor;

  /// Vertical gap between fields.
  final double spacing;

  bool get _signUp => mode == AuthMode.signUp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = accentColor ?? scheme.primary;
    final onAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : const Color(0xFF14171F);
    final time = Motion.duration(context, duration);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ModeSwitch(
          signUp: _signUp,
          labels: (signInLabel, signUpLabel),
          duration: time,
          curve: curve,
          onChanged: (v) =>
              onModeChanged(v ? AuthMode.signUp : AuthMode.signIn),
        ),
        SizedBox(height: spacing + 4),
        for (final field in signUpLeading) _unfold(field, time, fromTop: true),
        for (final field in sharedFields)
          Padding(
            padding: EdgeInsets.only(bottom: spacing),
            child: field,
          ),
        for (final field in signUpTrailing)
          _unfold(field, time, fromTop: false),
        SizedBox(height: spacing / 3),
        FilledButton(
          onPressed: onSubmit,
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: onAccent,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: time,
              switchInCurve: Interval(0.35, 1, curve: MotionCurves.enter),
              switchOutCurve: const Interval(0.5, 1),
              transitionBuilder: (child, animation) {
                final incoming = child.key == ValueKey(mode);
                final dy = (incoming ? 1.0 : -1.0) * (_signUp ? 1 : -1);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(0, dy),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: Text(
                _signUp ? signUpLabel : signInLabel,
                key: ValueKey(mode),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _unfold(Widget field, Duration time, {required bool fromTop}) {
    return ExcludeFocus(
      excluding: !_signUp,
      child: ExcludeSemantics(
        excluding: !_signUp,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _signUp ? 1 : 0),
          duration: time,
          curve: curve,
          builder: (context, t, child) => ClipRect(
            child: Align(
              alignment: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
              heightFactor: t.clamp(0, 1),
              child: Opacity(
                opacity: const Interval(0.4, 1).transform(t.clamp(0, 1)),
                child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: spacing),
            child: field,
          ),
        ),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.signUp,
    required this.labels,
    required this.duration,
    required this.curve,
    required this.onChanged,
  });

  final bool signUp;
  final (String, String) labels;
  final Duration duration;
  final Curve curve;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget label(String text, bool value) => Expanded(
      child: Semantics(
        button: true,
        selected: signUp == value,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(value),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: duration,
              style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: signUp == value
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
              ),
              child: Text(text, maxLines: 1, overflow: TextOverflow.fade),
            ),
          ),
        ),
      ),
    );

    return Container(
      height: 54,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: duration,
            curve: curve,
            alignment: signUp ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(children: [label(labels.$1, false), label(labels.$2, true)]),
        ],
      ),
    );
  }
}
