import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// A search button that opens into a field, its lens sliding to the far end
/// and turning into a clear button.
class ExpandingSearch extends StatefulWidget {
  /// Creates an expanding search field.
  const ExpandingSearch({
    super.key,
    this.controller,
    this.hintText = 'Search',
    this.onChanged,
    this.onSubmitted,
    this.onExpandedChanged,
    this.width = 300,
    this.height = 52,
    this.color,
    this.iconColor,
    this.duration = const Duration(milliseconds: 520),
    this.alignment = Alignment.centerRight,
  });

  /// Text controller. One is created when omitted.
  final TextEditingController? controller;

  /// Placeholder and accessibility label.
  final String hintText;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard action is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Called when the field opens or closes.
  final ValueChanged<bool>? onExpandedChanged;

  /// Width when open. Limited to the space available.
  final double width;

  /// Height, and width when closed.
  final double height;

  /// Field colour.
  final Color? color;

  /// Icon colour.
  final Color? iconColor;

  /// Length of the expansion.
  final Duration duration;

  /// Side that stays put while the field opens.
  final Alignment alignment;

  @override
  State<ExpandingSearch> createState() => _ExpandingSearchState();
}

class _ExpandingSearchState extends State<ExpandingSearch> {
  final FocusNode _focus = FocusNode();
  TextEditingController? _own;
  bool _open = false;

  TextEditingController get _text =>
      widget.controller ?? (_own ??= TextEditingController());

  void _toggle() {
    // The first press clears, the second closes.
    if (_open && _text.text.isNotEmpty) {
      _text.clear();
      widget.onChanged?.call('');
      return;
    }
    setState(() => _open = !_open);
    _open ? _focus.requestFocus() : _focus.unfocus();
    widget.onExpandedChanged?.call(_open);
  }

  @override
  void dispose() {
    _focus.dispose();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = Motion.duration(context, widget.duration);
    final icon = widget.iconColor ?? scheme.onSurface;
    return LayoutBuilder(
      builder: (context, box) {
        final open = widget.width.clamp(widget.height, box.maxWidth);
        return Align(
          alignment: widget.alignment,
          heightFactor: 1,
          widthFactor: 1,
          child: AnimatedContainer(
            duration: time,
            curve: const SpringCurve(damping: 0.8),
            width: _open ? open : widget.height,
            height: widget.height,
            decoration: BoxDecoration(
              color: widget.color ?? scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: widget.height * 0.42,
                  right: widget.height,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: !_open,
                    child: ExcludeSemantics(
                      excluding: !_open,
                      child: AnimatedOpacity(
                        duration: time,
                        curve: _open
                            ? const Interval(0.35, 1)
                            : const Interval(0, 0.3),
                        opacity: _open ? 1 : 0,
                        child: Center(
                          child: TextField(
                            controller: _text,
                            focusNode: _focus,
                            onChanged: widget.onChanged,
                            onSubmitted: widget.onSubmitted,
                            textInputAction: TextInputAction.search,
                            style: TextStyle(
                              fontSize: 16,
                              color: scheme.onSurface,
                            ),
                            decoration: InputDecoration.collapsed(
                              hintText: widget.hintText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  width: widget.height,
                  height: widget.height,
                  child: Semantics(
                    button: true,
                    label: _open ? 'Close search' : widget.hintText,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggle,
                      child: Center(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: _open ? 1 : 0),
                          duration: time,
                          curve: MotionCurves.move,
                          builder: (context, t, _) => CustomPaint(
                            size: Size.square(widget.height * 0.42),
                            painter: _LensPainter(t, icon),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Lens whose rim unwinds while the handle grows into a cross.
class _LensPainter extends CustomPainter {
  _LensPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.11
      ..strokeCap = StrokeCap.round
      ..color = color;
    final rim = 1 - const Interval(0, 0.55).transform(t);
    final cross = const Interval(0.45, 1).transform(t);
    final lens = Offset(u * 0.42, u * 0.42);
    final r = u * 0.32;
    if (rim > 0) {
      // Starts at the handle joint so the stroke appears to reel in.
      canvas.drawArc(
        Rect.fromCircle(center: lens, radius: r),
        0.7854,
        6.2832 * rim,
        false,
        paint,
      );
    }
    final joint = lens + Offset(r, r) * 0.7071;
    canvas.drawLine(
      Offset.lerp(joint, Offset(u * 0.2, u * 0.2), t)!,
      Offset.lerp(Offset(u * 0.92, u * 0.92), Offset(u * 0.8, u * 0.8), t)!,
      paint,
    );
    if (cross > 0) {
      final a = Offset(u * 0.8, u * 0.2);
      canvas.drawLine(
        a,
        Offset.lerp(a, Offset(u * 0.2, u * 0.8), cross)!,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LensPainter old) => old.t != t || old.color != color;
}
