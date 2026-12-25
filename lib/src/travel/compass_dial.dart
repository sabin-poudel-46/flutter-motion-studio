import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';

/// Compass whose card swings like one floating in liquid.
///
/// Headings wrap: going from 350° to 10° turns 20°, not 340°.
class CompassDial extends StatefulWidget {
  /// Creates a compass.
  const CompassDial({
    super.key,
    required this.heading,
    this.bearing,
    this.size = 230,
    this.color,
    this.northColor = const Color(0xFFE0402F),
    this.bearingColor,
    this.backgroundColor,
    this.bounce = 0.42,
    this.duration = const Duration(milliseconds: 760),
    this.showReadout = true,
  });

  /// Direction the device faces, in degrees clockwise from north.
  final double heading;

  /// Direction of the destination in degrees, or null for none.
  final double? bearing;

  /// Diameter.
  final double size;

  /// Marks and letters. Defaults to the theme's text colour.
  final Color? color;

  /// North mark.
  final Color northColor;

  /// Destination mark. Defaults to primary.
  final Color? bearingColor;

  /// Face colour. Defaults to surface.
  final Color? backgroundColor;

  /// How much the card swings past, from 0 to 1.
  final double bounce;

  /// Perceived time to settle.
  final Duration duration;

  /// Whether to show the heading in the middle.
  final bool showReadout;

  @override
  State<CompassDial> createState() => _CompassDialState();
}

class _CompassDialState extends State<CompassDial> {
  late double _turn = widget.heading;
  late double _aim = widget.bearing ?? 0;

  /// The equivalent of [to] nearest to [from].
  static double _near(double from, double to) =>
      from + ((to - from + 180) % 360 + 360) % 360 - 180;

  @override
  void didUpdateWidget(CompassDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _turn = _near(_turn, widget.heading);
    if (widget.bearing != null) _aim = _near(_aim, widget.bearing!);
  }

  static String _name(double degrees) => const [
    'N',
    'NE',
    'E',
    'SE',
    'S',
    'SW',
    'W',
    'NW',
  ][((degrees % 360 + 382.5) % 360) ~/ 45];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spring = SpringDescription.withDurationAndBounce(
      duration: widget.duration,
      bounce: widget.bounce,
    );
    final heading = (widget.heading % 360).round() % 360;
    final style = DefaultTextStyle.of(context).style;
    return Semantics(
      label: 'Compass',
      value: '$heading degrees ${_name(widget.heading)}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: SpringBuilder(
          value: _turn,
          spring: spring,
          builder: (context, turn, _) => SpringBuilder(
            value: _aim,
            spring: spring,
            builder: (context, aim, _) => SpringBuilder(
              value: widget.bearing == null ? 0 : 1,
              builder: (context, shown, _) {
                final off = ((aim - turn + 180) % 360 + 360) % 360 - 180;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CompassPainter(
                          turn: turn,
                          aim: aim,
                          shown: shown.clamp(0, 1),
                          // The destination mark swells when you face it.
                          onTarget: (1 - off.abs() / 12).clamp(0, 1),
                          ink: widget.color ?? scheme.onSurface,
                          north: widget.northColor,
                          bearing: widget.bearingColor ?? scheme.primary,
                          face: widget.backgroundColor ?? scheme.surface,
                          style: style,
                        ),
                      ),
                    ),
                    if (widget.showReadout)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${(turn % 360).round() % 360}°',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: widget.size * 0.17,
                              height: 1.05,
                              letterSpacing: -1,
                              fontWeight: FontWeight.w800,
                              color: widget.color ?? scheme.onSurface,
                            ),
                          ),
                          Text(
                            _name(turn),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: widget.size * 0.07,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.turn,
    required this.aim,
    required this.shown,
    required this.onTarget,
    required this.ink,
    required this.north,
    required this.bearing,
    required this.face,
    required this.style,
  });

  final double turn;
  final double aim;
  final double shown;
  final double onTarget;
  final Color ink;
  final Color north;
  final Color bearing;
  final Color face;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas
      ..drawCircle(c, r, Paint()..color = face)
      ..translate(c.dx, c.dy);
    double rad(double degrees) => (degrees - 90) * math.pi / 180;

    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var d = 0; d < 360; d += 6) {
      final major = d % 30 == 0;
      if (d % 90 == 0) continue;
      final a = rad(d - turn);
      canvas.drawLine(
        Offset.fromDirection(a, r * 0.84),
        Offset.fromDirection(a, r * (major ? 0.74 : 0.79)),
        tick
          ..strokeWidth = r * (major ? 0.022 : 0.012)
          ..color = ink.withValues(alpha: major ? 0.75 : 0.32),
      );
    }
    for (final (d, letter) in const [
      (0.0, 'N'),
      (90.0, 'E'),
      (180.0, 'S'),
      (270.0, 'W'),
    ]) {
      final text = TextPainter(
        text: TextSpan(
          text: letter,
          style: style.copyWith(
            fontSize: r * 0.17,
            height: 1,
            letterSpacing: 0,
            fontWeight: FontWeight.w800,
            color: d == 0 ? north : ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Letters ride round but stay upright.
      text.paint(
        canvas,
        Offset.fromDirection(rad(d - turn), r * 0.78) -
            text.size.center(Offset.zero),
      );
      text.dispose();
    }

    // Lubber line: the fixed mark you read against.
    final top = r * 0.985;
    canvas.drawPath(
      Path()
        ..moveTo(0, -top + r * 0.12)
        ..lineTo(-r * 0.055, -top)
        ..lineTo(r * 0.055, -top)
        ..close(),
      Paint()..color = ink,
    );

    if (shown > 0) {
      final p = Offset.fromDirection(rad(aim - turn), r * 0.55);
      final dot = r * (0.06 + 0.035 * onTarget) * shown;
      canvas
        ..drawCircle(
          p,
          dot * (1 + 1.1 * onTarget),
          Paint()..color = bearing.withValues(alpha: 0.24 * onTarget),
        )
        ..drawCircle(p, dot, Paint()..color = bearing);
    }
  }

  @override
  bool shouldRepaint(_CompassPainter old) => true;
}
