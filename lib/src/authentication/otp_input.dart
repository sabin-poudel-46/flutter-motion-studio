import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/motion.dart';

/// Verification state shown by [OtpInput].
enum OtpStatus {
  /// Waiting for input.
  idle,

  /// The code was accepted.
  success,

  /// The code was rejected.
  error,
}

/// One-time-code input with springing cells.
///
/// A single real text field sits over the cells, so paste, SMS autofill and
/// screen readers work as they would for any other field.
class OtpInput extends StatefulWidget {
  /// Creates a code input with [length] cells.
  const OtpInput({
    super.key,
    this.length = 6,
    this.status = OtpStatus.idle,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.onChanged,
    this.onCompleted,
    this.accentColor,
    this.successColor = const Color(0xFF1C9A62),
    this.errorColor,
    this.radius = 14,
    this.gap = 8,
    this.semanticLabel = 'One-time code',
  });

  /// Number of digits.
  final int length;

  /// Drives the success wave and the error shake.
  final OtpStatus status;

  /// Text controller. One is created when omitted.
  final TextEditingController? controller;

  /// Focus node. One is created when omitted.
  final FocusNode? focusNode;

  /// Whether to take focus immediately.
  final bool autofocus;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the last cell is filled.
  final ValueChanged<String>? onCompleted;

  /// Colour of the active cell. Defaults to primary.
  final Color? accentColor;

  /// Colour of accepted cells.
  final Color successColor;

  /// Colour of rejected cells. Defaults to the theme's error colour.
  final Color? errorColor;

  /// Cell corner radius.
  final double radius;

  /// Space between cells.
  final double gap;

  /// Accessibility label for the field.
  final String semanticLabel;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> with TickerProviderStateMixin {
  TextEditingController? _ownText;
  FocusNode? _ownFocus;
  late final AnimationController _result = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );
  late final AnimationController _caret = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );

  TextEditingController get _text =>
      widget.controller ?? (_ownText ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(OtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownText)?.removeListener(_onText);
      _text.addListener(_onText);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
    if (oldWidget.status != widget.status) {
      widget.status == OtpStatus.idle
          ? _result.value = 0
          : Motion.play(context, _result);
    }
  }

  void _onText() => setState(() {});

  void _onFocus() {
    if (_focus.hasFocus) {
      Motion.loop(context, _caret, reverse: true, rest: 1);
    } else {
      _caret.stop();
    }
    setState(() {});
  }

  void _handleChanged(String value) {
    widget.onChanged?.call(value);
    if (value.length == widget.length) widget.onCompleted?.call(value);
  }

  @override
  void dispose() {
    _text.removeListener(_onText);
    _focus.removeListener(_onFocus);
    _ownText?.dispose();
    _ownFocus?.dispose();
    _result.dispose();
    _caret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _result,
      builder: (context, child) {
        final t = _result.value;
        final dx = widget.status == OtpStatus.error
            ? math.sin(t * math.pi * 6) * math.pow(1 - t, 1.6) * 12
            : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Stack(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < widget.length; i++) ...[
                  if (i > 0) SizedBox(width: widget.gap),
                  Expanded(child: _buildCell(context, i)),
                ],
              ],
            ),
          ),
          Positioned.fill(
            child: Semantics(
              label: widget.semanticLabel,
              child: TextField(
                controller: _text,
                focusNode: _focus,
                autofocus: widget.autofocus,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                showCursor: false,
                enableInteractiveSelection: false,
                style: const TextStyle(color: Colors.transparent, fontSize: 1),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onChanged: _handleChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCell(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final value = _text.text;
    final filled = index < value.length;
    final active =
        _focus.hasFocus &&
        widget.status == OtpStatus.idle &&
        index == value.length;
    final accent = widget.accentColor ?? scheme.primary;
    final tone = switch (widget.status) {
      OtpStatus.idle => active ? accent : null,
      OtpStatus.success => widget.successColor,
      OtpStatus.error => widget.errorColor ?? scheme.error,
    };
    final step = Motion.duration(context, const Duration(milliseconds: 220));
    final delay = widget.status == OtpStatus.success ? index * 0.4 : 0.0;

    final cell = SpringBuilder(
      value: active ? 1 : 0,
      spring: MotionSprings.bouncy,
      builder: (context, focus, child) => Transform.translate(
        offset: Offset(0, -3 * focus),
        child: AspectRatio(aspectRatio: 0.82, child: child),
      ),
      child: AnimatedContainer(
        duration: step * (1 + delay),
        curve: Interval(delay / (1 + delay), 1, curve: Curves.easeOut),
        decoration: BoxDecoration(
          color:
              tone?.withValues(alpha: 0.1) ??
              scheme.onSurface.withValues(alpha: filled ? 0.09 : 0.05),
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: tone ?? Colors.transparent, width: 2),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (active)
              FadeTransition(
                opacity: _caret,
                child: Container(
                  width: 2,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            SpringBuilder(
              value: filled ? 1 : 0,
              spring: MotionSprings.bouncy,
              builder: (context, t, child) => Opacity(
                opacity: t.clamp(0, 1),
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - t)),
                  child: Transform.scale(
                    scale: 0.5 + 0.5 * t.clamp(0, 2),
                    child: child,
                  ),
                ),
              ),
              child: FittedBox(
                child: Text(
                  filled ? value[index] : '0',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: widget.status == OtpStatus.idle
                        ? scheme.onSurface
                        : tone,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _result,
      builder: (context, child) {
        if (widget.status != OtpStatus.success) return child!;
        final start = index / widget.length * 0.55;
        final p = ((_result.value - start) / 0.45).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -14 * math.sin(p * math.pi) * (1 - p * 0.3)),
          child: child,
        );
      },
      child: cell,
    );
  }
}
