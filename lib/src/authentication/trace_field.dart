import 'package:flutter/material.dart';

import '../core/motion.dart';

/// A text field whose outline is drawn around it on focus.
///
/// The label lifts into a notch and the accent stroke leaves that notch in
/// both directions, meeting itself on the far side.
class TraceField extends StatefulWidget {
  /// Creates an outlined field with a traced focus ring.
  const TraceField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.prefix,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.duration = const Duration(milliseconds: 620),
    this.curve = MotionCurves.move,
    this.accentColor,
    this.radius = 14,
    this.height = 56,
  });

  /// Floating label.
  final String label;

  /// Text controller. One is created when omitted.
  final TextEditingController? controller;

  /// Focus node. One is created when omitted.
  final FocusNode? focusNode;

  /// Widget before the text, usually an icon.
  final Widget? prefix;

  /// Widget after the text.
  final Widget? suffix;

  /// Hides the text, for passwords.
  final bool obscureText;

  /// Keyboard to request.
  final TextInputType? keyboardType;

  /// Keyboard action button.
  final TextInputAction? textInputAction;

  /// Autofill hints passed to the platform.
  final Iterable<String>? autofillHints;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard action is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Time to trace the whole outline.
  final Duration duration;

  /// Easing of the trace.
  final Curve curve;

  /// Stroke and label colour when focused. Defaults to primary.
  final Color? accentColor;

  /// Corner radius.
  final double radius;

  /// Field height at the default text scale.
  final double height;

  @override
  State<TraceField> createState() => _TraceFieldState();
}

class _TraceFieldState extends State<TraceField> with TickerProviderStateMixin {
  static const _labelScale = 0.78;

  TextEditingController? _ownController;
  FocusNode? _ownFocus;
  late final AnimationController _trace = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.duration * 0.6,
  );
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: widget.duration * 0.5,
  );

  TextEditingController get _text =>
      widget.controller ?? (_ownController ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_sync);
    _text.addListener(_sync);
    if (_text.text.isNotEmpty) _lift.value = 1;
  }

  @override
  void didUpdateWidget(TraceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _trace.duration = widget.duration;
    _lift.duration = widget.duration * 0.5;
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_sync);
      _text.addListener(_sync);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_sync);
      _focus.addListener(_sync);
    }
  }

  void _sync() {
    final focused = _focus.hasFocus;
    final lifted = focused || _text.text.isNotEmpty;
    if (Motion.reduced(context)) {
      _trace.value = focused ? 1 : 0;
      _lift.value = lifted ? 1 : 0;
      return;
    }
    focused ? _trace.forward() : _trace.reverse();
    lifted ? _lift.forward() : _lift.reverse();
  }

  @override
  void dispose() {
    _focus.removeListener(_sync);
    _text.removeListener(_sync);
    _ownController?.dispose();
    _ownFocus?.dispose();
    _trace.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style.copyWith(fontSize: 16);
    final labelPainter = TextPainter(
      text: TextSpan(text: widget.label, style: base),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final labelSize = labelPainter.size;
    labelPainter.dispose();
    final height = widget.height + (scaler.scale(16) - 16);
    final inset = widget.prefix == null ? 16.0 : 48.0;
    final lift = CurvedAnimation(parent: _lift, curve: MotionCurves.enter);

    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _TracePainter(
          trace: CurvedAnimation(parent: _trace, curve: widget.curve),
          lift: lift,
          labelWidth: labelSize.width * _labelScale,
          radius: widget.radius,
          outline: scheme.outlineVariant,
          accent: accent,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Row(
                children: [
                  if (widget.prefix != null)
                    SizedBox(
                      width: 48,
                      child: IconTheme.merge(
                        data: IconThemeData(
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                        child: widget.prefix!,
                      ),
                    )
                  else
                    const SizedBox(width: 16),
                  Expanded(
                    child: Semantics(
                      label: widget.label,
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        obscureText: widget.obscureText,
                        keyboardType: widget.keyboardType,
                        textInputAction: widget.textInputAction,
                        autofillHints: widget.autofillHints,
                        onChanged: widget.onChanged,
                        onSubmitted: widget.onSubmitted,
                        cursorColor: accent,
                        style: base.copyWith(color: scheme.onSurface),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isCollapsed: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ),
                  ?widget.suffix,
                  SizedBox(width: widget.suffix == null ? 16 : 4),
                ],
              ),
            ),
            AnimatedBuilder(
              animation: Listenable.merge([lift, _trace]),
              builder: (context, child) {
                final t = lift.value;
                return Positioned(
                  left: inset + (_TracePainter.notchStart + 4 - inset) * t,
                  top:
                      (height - labelSize.height) / 2 * (1 - t) -
                      labelSize.height * _labelScale / 2 * t,
                  // Decorative: taps and semantics belong to the field.
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Transform.scale(
                        scale: 1 + (_labelScale - 1) * t,
                        alignment: Alignment.topLeft,
                        child: Text(
                          widget.label,
                          style: base.copyWith(
                            color: Color.lerp(
                              scheme.onSurfaceVariant,
                              accent,
                              _trace.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter({
    required this.trace,
    required this.lift,
    required this.labelWidth,
    required this.radius,
    required this.outline,
    required this.accent,
  }) : super(repaint: Listenable.merge([trace, lift]));

  static const notchStart = 12.0;

  final Animation<double> trace;
  final Animation<double> lift;
  final double labelWidth;
  final double radius;
  final Color outline;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.75);
    final r = Radius.circular(radius);
    final notch = (labelWidth + 8) * lift.value;
    final left = notchStart + 0.75;
    final path = Path()
      ..moveTo(left + notch, rect.top)
      ..lineTo(rect.right - radius, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + radius), radius: r)
      ..lineTo(rect.right, rect.bottom - radius)
      ..arcToPoint(Offset(rect.right - radius, rect.bottom), radius: r)
      ..lineTo(rect.left + radius, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - radius), radius: r)
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(Offset(rect.left + radius, rect.top), radius: r)
      ..lineTo(left, rect.top);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = outline;
    canvas.drawPath(path, paint);

    final t = trace.value;
    if (t <= 0) return;
    final metric = path.computeMetrics().first;
    final reach = metric.length / 2 * t;
    paint
      ..color = accent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(metric.extractPath(0, reach), paint)
      ..drawPath(
        metric.extractPath(metric.length - reach, metric.length),
        paint,
      );
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.labelWidth != labelWidth ||
      old.outline != outline ||
      old.accent != accent ||
      old.radius != radius;
}
