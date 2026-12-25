import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Paragraphs that step back from the one you are working on, which is kept at
/// a steady height like paper in a typewriter.
class FocusParagraphs extends StatefulWidget {
  /// Creates a focused text.
  const FocusParagraphs({
    super.key,
    required this.paragraphs,
    required this.current,
    required this.onFocus,
    this.height = 320,
    this.style,
    this.gap = 18,
    this.dim = 0.5,
    this.anchor = 0.35,
    this.duration = const Duration(milliseconds: 460),
    this.curve = MotionCurves.move,
  });

  /// The text, paragraph by paragraph.
  final List<String> paragraphs;

  /// Paragraph in focus. Null shows everything in full ink.
  final int? current;

  /// Called with a tapped paragraph, or null when the current one is tapped.
  final ValueChanged<int?> onFocus;

  /// Height of the window on the text.
  final double height;

  /// Text style.
  final TextStyle? style;

  /// Space between paragraphs.
  final double gap;

  /// Strength of each step away from the focus, multiplied per paragraph.
  final double dim;

  /// Where the focus rests, from the top (0) to the bottom (1).
  final double anchor;

  /// Length of the change.
  final Duration duration;

  /// Easing of the scroll to the paragraph in focus.
  final Curve curve;

  @override
  State<FocusParagraphs> createState() => _FocusParagraphsState();
}

class _FocusParagraphsState extends State<FocusParagraphs> {
  final ScrollController _scroll = ScrollController();
  late List<GlobalKey> _keys = _make();

  List<GlobalKey> _make() => [
    for (var i = 0; i < widget.paragraphs.length; i++) GlobalKey(),
  ];

  @override
  void didUpdateWidget(FocusParagraphs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paragraphs.length != widget.paragraphs.length) {
      _keys = _make();
    }
    if (oldWidget.current != widget.current && widget.current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centre());
    }
  }

  void _centre() {
    final at = widget.current;
    if (!mounted || at == null || at >= _keys.length) return;
    final target = _keys[at].currentContext?.findRenderObject();
    if (target == null || !_scroll.hasClients) return;
    // Not Scrollable.ensureVisible, which also moves the page around us.
    _scroll.position.ensureVisible(
      target,
      alignment: widget.anchor,
      duration: Motion.duration(context, widget.duration),
      curve: widget.curve,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final ink = style.color ?? Theme.of(context).colorScheme.onSurface;
    final at = widget.current;
    return SizedBox(
      height: widget.height,
      child: SingleChildScrollView(
        controller: _scroll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, text) in widget.paragraphs.indexed)
              Semantics(
                key: _keys[i],
                button: true,
                selected: i == at,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onFocus(i == at ? null : i),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: widget.gap / 2),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          end: at == null
                              ? 1
                              : math
                                    .pow(widget.dim, (i - at).abs())
                                    .toDouble()
                                    .clamp(0.12, 1),
                        ),
                        duration: Motion.duration(context, widget.duration),
                        curve: Curves.easeOut,
                        // Fades the ink rather than a layer over the text.
                        builder: (context, v, _) => Text(
                          text,
                          style: style.copyWith(
                            color: ink.withValues(alpha: ink.a * v),
                          ),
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
  }
}
