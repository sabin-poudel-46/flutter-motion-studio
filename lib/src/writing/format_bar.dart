import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// One switch on a [FormatBar].
class FormatTool {
  /// Creates a tool.
  const FormatTool(this.icon, this.label);

  /// Icon.
  final IconData icon;

  /// Accessibility label.
  final String label;
}

/// A formatting bar. Neighbouring switches melt together when both are on, and
/// the bar turns over to offer paragraph styles.
class FormatBar extends StatelessWidget {
  /// Creates a formatting bar.
  const FormatBar({
    super.key,
    required this.tools,
    required this.active,
    required this.onToggle,
    required this.styles,
    required this.style,
    required this.onStyle,
    required this.stylesOpen,
    required this.onStylesOpen,
    this.color,
    this.activeColor,
    this.iconSize = 22,
  });

  /// Switches such as bold and italic.
  final List<FormatTool> tools;

  /// Indexes of the switches that are on.
  final Set<int> active;

  /// Called with a tapped switch.
  final ValueChanged<int> onToggle;

  /// Names of the paragraph styles.
  final List<String> styles;

  /// Current paragraph style.
  final int style;

  /// Called with a chosen style.
  final ValueChanged<int> onStyle;

  /// Whether the styles are on show instead of the switches.
  final bool stylesOpen;

  /// Called with the opposite of [stylesOpen].
  final ValueChanged<bool> onStylesOpen;

  /// Bar colour.
  final Color? color;

  /// Colour behind what is on.
  final Color? activeColor;

  /// Icon size.
  final double iconSize;

  static const double _cell = 48;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = activeColor ?? scheme.primary;
    final on = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : const Color(0xFF17191F);
    return Material(
      color: color ?? scheme.surface,
      elevation: 3,
      shadowColor: const Color(0x55000000),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              expanded: stylesOpen,
              label: 'Paragraph style, ${styles[style]}',
              excludeSemantics: true,
              onTap: () => onStylesOpen(!stylesOpen),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onStylesOpen(!stylesOpen),
                child: SizedBox(
                  width: _cell,
                  height: _cell,
                  child: SpringBuilder(
                    value: stylesOpen ? 1 : 0,
                    builder: (context, t, _) => CustomPaint(
                      painter: _LettersPainter(t, scheme.onSurface),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 1,
              height: 26,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: scheme.onSurface.withValues(alpha: 0.14),
            ),
            Flexible(
              child: MotionSize(
                duration: Motion.duration(
                  context,
                  const Duration(milliseconds: 340),
                ),
                curve: MotionCurves.enter,
                alignment: Alignment.centerLeft,
                child: SpringBuilder(
                  value: stylesOpen ? 1 : 0,
                  spring: MotionSprings.smooth,
                  builder: (context, t, _) {
                    final showStyles = t > 0.5;
                    // Half a turn each way, one row handing over to the other.
                    final by = showStyles ? 1 - t : -t;
                    return Opacity(
                      opacity: (1 - by.abs() * 2).clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, by * _cell * 0.9),
                        child: showStyles
                            ? _styles(context, scheme, fill, on)
                            : _tools(context, scheme, fill, on),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tools(
    BuildContext context,
    ColorScheme scheme,
    Color fill,
    Color on,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: ValuesBuilder(
      values: [
        for (var i = 0; i < tools.length; i++) active.contains(i) ? 1 : 0,
      ],
      duration: Motion.duration(context, const Duration(milliseconds: 260)),
      curve: Curves.easeOutCubic,
      builder: (context, values) => CustomPaint(
        painter: _MeltPainter(values, fill, _cell),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, tool) in tools.indexed)
              Semantics(
                button: true,
                toggled: active.contains(i),
                label: tool.label,
                excludeSemantics: true,
                onTap: () => onToggle(i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onToggle(i),
                  child: SizedBox(
                    width: _cell,
                    height: _cell,
                    child: Icon(
                      tool.icon,
                      size: iconSize,
                      color: Color.lerp(scheme.onSurface, on, values[i]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _styles(
    BuildContext context,
    ColorScheme scheme,
    Color fill,
    Color on,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, name) in styles.indexed)
          Semantics(
            button: true,
            selected: i == style,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onStyle(i),
              child: AnimatedContainer(
                duration: Motion.duration(
                  context,
                  const Duration(milliseconds: 220),
                ),
                height: _cell,
                constraints: const BoxConstraints(minWidth: _cell),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fill.withValues(alpha: i == style ? 1 : 0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: i == style ? on : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// One shape for every run of switches that are on.
class _MeltPainter extends CustomPainter {
  _MeltPainter(this.values, this.color, this.cell);
  final List<double> values;
  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 3.0;
    const corner = 12.0;
    for (final (i, v) in values.indexed) {
      if (v < 0.01) continue;
      final before = i == 0 ? 0.0 : math.min(v, values[i - 1]);
      final after = i == values.length - 1 ? 0.0 : math.min(v, values[i + 1]);
      final shrink = (1 - v) * cell * 0.22;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            i * cell + inset * (1 - before) + shrink,
            inset + shrink,
            // Half a pixel over the seam, so none shows.
            (i + 1) * cell -
                inset * (1 - after) -
                shrink +
                (after > 0.9 ? 0.5 : 0),
            size.height - inset - shrink,
          ),
          topLeft: Radius.circular(corner * (1 - before)),
          bottomLeft: Radius.circular(corner * (1 - before)),
          topRight: Radius.circular(corner * (1 - after)),
          bottomRight: Radius.circular(corner * (1 - after)),
        ),
        Paint()..color = color.withValues(alpha: color.a * v),
      );
    }
  }

  @override
  bool shouldRepaint(_MeltPainter old) => true;
}

/// The letters Aa, which turn into a cross.
class _LettersPainter extends CustomPainter {
  _LettersPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.translate(size.width / 2, size.height / 2);
    Offset mix(double ax, double ay, double bx, double by) =>
        Offset(ax + (bx - ax) * t, ay + (by - ay) * t);
    // Both legs of the capital become the strokes of the cross.
    canvas
      ..drawLine(mix(-12, 7, -7, 7), mix(-6, -8, 7, -7), pen)
      ..drawLine(mix(0, 7, 7, 7), mix(-6, -8, -7, -7), pen);
    final rest = (1 - t * 1.6).clamp(0.0, 1.0);
    if (rest == 0) return;
    pen.color = color.withValues(alpha: color.a * rest);
    canvas
      ..drawLine(const Offset(-9.8, 2), const Offset(-2.2, 2), pen)
      ..drawCircle(const Offset(7.5, 3.2), 3.9, pen)
      ..drawLine(const Offset(11.6, -0.8), const Offset(11.6, 7), pen);
  }

  @override
  bool shouldRepaint(_LettersPainter old) => old.t != t || old.color != color;
}
