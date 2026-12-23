import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Text controller that can show part of its text as bullets.
///
/// [PasswordRevealField] animates [reveal]; you only need this class if you
/// want to own the controller.
class PasswordRevealController extends TextEditingController {
  /// Creates a controller, optionally with initial [text].
  PasswordRevealController({super.text});

  double _reveal = 0;

  /// 0 shows only bullets, 1 shows the plain text.
  double get reveal => _reveal;
  set reveal(double value) {
    if (value == _reveal) return;
    _reveal = value;
    notifyListeners();
  }

  /// Colour of the character currently being decoded.
  Color? edgeColor;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final glyphs = text.characters.toList();
    final head = _reveal * (glyphs.length + 2);
    return TextSpan(
      style: style,
      children: [
        for (final (i, glyph) in glyphs.indexed)
          if (head - i >= 2)
            TextSpan(text: glyph)
          else if (head - i > 0)
            TextSpan(
              text: glyph,
              style: TextStyle(color: edgeColor),
            )
          else
            // Bullets must occupy the same number of code units as the glyph
            // they replace, or the caret would drift.
            TextSpan(text: '•' * glyph.length),
      ],
    );
  }
}

/// A password field that decodes from left to right when the eye opens.
class PasswordRevealField extends StatefulWidget {
  /// Creates a password field with an animated visibility toggle.
  const PasswordRevealField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText = 'Password',
    this.onChanged,
    this.onSubmitted,
    this.duration = const Duration(milliseconds: 520),
    this.accentColor,
    this.radius = 14,
    this.showLabel = 'Show password',
    this.hideLabel = 'Hide password',
  });

  /// Controller holding the password.
  final PasswordRevealController? controller;

  /// Focus node for the field.
  final FocusNode? focusNode;

  /// Placeholder and accessibility label.
  final String hintText;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard action is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Time to decode the full password.
  final Duration duration;

  /// Colour of the decoding edge and the open eye. Defaults to primary.
  final Color? accentColor;

  /// Corner radius.
  final double radius;

  /// Accessibility label of the toggle while hidden.
  final String showLabel;

  /// Accessibility label of the toggle while visible.
  final String hideLabel;

  @override
  State<PasswordRevealField> createState() => _PasswordRevealFieldState();
}

class _PasswordRevealFieldState extends State<PasswordRevealField>
    with SingleTickerProviderStateMixin {
  PasswordRevealController? _own;
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..addListener(() => _text.reveal = _controller.value)
        ..addStatusListener((_) => setState(() {}));
  bool _visible = false;

  PasswordRevealController get _text =>
      widget.controller ?? (_own ??= PasswordRevealController());

  void _toggle() {
    setState(() => _visible = !_visible);
    Motion.drive(
      context,
      _controller,
      _visible ? 1 : 0,
      curve: Curves.easeInOut,
    );
  }

  @override
  void didUpdateWidget(PasswordRevealField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
  }

  @override
  void dispose() {
    _controller.dispose();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;
    _text.edgeColor = accent;
    // At rest the platform must know this is a secure field, so real obscuring
    // is only lifted while the text is (becoming) visible.
    final secure = !_visible && _controller.isDismissed;

    return TextField(
      controller: _text,
      focusNode: widget.focusNode,
      obscureText: secure,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: const [AutofillHints.password],
      cursorColor: accent,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: const TextStyle(fontSize: 17, letterSpacing: 0.6),
      decoration: InputDecoration(
        hintText: widget.hintText,
        filled: true,
        fillColor: scheme.onSurface.withValues(alpha: 0.06),
        contentPadding: const EdgeInsets.fromLTRB(18, 18, 8, 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(widget.radius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(widget.radius),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        suffixIcon: IconButton(
          tooltip: _visible ? widget.hideLabel : widget.showLabel,
          onPressed: _toggle,
          icon: CustomPaint(
            size: const Size(26, 26),
            painter: _EyePainter(
              open: CurvedAnimation(
                parent: _controller,
                curve: const Interval(0, 0.6, curve: Curves.easeOutBack),
                reverseCurve: Curves.easeIn,
              ),
              closedColor: scheme.onSurfaceVariant,
              openColor: accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _EyePainter extends CustomPainter {
  _EyePainter({
    required this.open,
    required this.closedColor,
    required this.openColor,
  }) : super(repaint: open);

  final Animation<double> open;
  final Color closedColor;
  final Color openColor;

  @override
  void paint(Canvas canvas, Size size) {
    final t = open.value;
    final c = size.center(Offset.zero);
    final w = size.width * 0.42;
    final h = size.height * 0.5;
    final color = Color.lerp(closedColor, openColor, t.clamp(0, 1))!;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final l = c.translate(-w, 0);
    final r = c.translate(w, 0);
    final eye = Path()
      ..moveTo(l.dx, l.dy)
      ..quadraticBezierTo(c.dx, c.dy + h * (1 - 2 * t), r.dx, r.dy)
      ..quadraticBezierTo(c.dx, c.dy + h, l.dx, l.dy)
      ..close();
    canvas.drawPath(eye, stroke);

    canvas
      ..save()
      ..clipPath(eye)
      ..drawCircle(
        c,
        size.width * 0.13 * t.clamp(0, 1.4),
        Paint()..color = color,
      )
      ..restore();

    final lash = (1 - t * 2).clamp(0.0, 1.0);
    if (lash > 0) {
      for (final x in const [-0.62, 0.0, 0.62]) {
        final from = Offset(c.dx + w * x, c.dy + h * 0.5 * (1 - x * x));
        final dir = Offset(x * 0.7, 1) * size.height * 0.15 * lash;
        canvas.drawLine(from, from + dir, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_EyePainter old) =>
      old.closedColor != closedColor || old.openColor != openColor;
}
