import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Holds one mutable value for a demo.
class Hold<T> extends StatefulWidget {
  const Hold(this.initial, this.builder, {super.key});
  final T initial;
  final Widget Function(BuildContext context, T value, ValueChanged<T> set)
  builder;

  @override
  State<Hold<T>> createState() => _HoldState<T>();
}

class _HoldState<T> extends State<Hold<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) => widget.builder(context, _value, (v) {
    if (mounted) setState(() => _value = v);
  });
}

/// Keeps a disposable object alive for the lifetime of a demo.
class Keep<T> extends StatefulWidget {
  const Keep({
    super.key,
    required this.create,
    required this.dispose,
    required this.builder,
  });
  final T Function(TickerProvider vsync) create;
  final void Function(T value) dispose;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Keep<T>> createState() => _KeepState<T>();
}

class _KeepState<T> extends State<Keep<T>> with TickerProviderStateMixin {
  late final T _value = widget.create(this);

  @override
  void dispose() {
    widget.dispose(_value);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

/// A white sheet that groups demo content.
class Sheet extends StatelessWidget {
  const Sheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(24),
    ),
    child: child,
  );
}

/// A plain filled text field for demos whose subject is something else.
class PlainField extends StatelessWidget {
  const PlainField(this.label, {super.key, this.icon, this.obscure = false});
  final String label;
  final IconData? icon;
  final bool obscure;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      obscureText: obscure,
      style: const TextStyle(fontSize: 15),
      decoration: InputDecoration(
        hintText: label,
        isDense: true,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
        filled: true,
        fillColor: scheme.onSurface.withValues(alpha: 0.055),
        contentPadding: const EdgeInsets.all(14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Generated portraits, so the demos ship without photographs of anyone.
class Portrait extends StatelessWidget {
  const Portrait(this.seed, {super.key});
  final int seed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PortraitPainter(seed),
    child: const SizedBox.expand(),
  );
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.seed);
  final int seed;

  static const _sets = [
    // background, shirt, skin, hair, blush
    [0xFFFFC46B, 0xFF3657E0, 0xFFC98058, 0xFF2B1B2E, 0xFFB56A49],
    [0xFF9AD1C3, 0xFFF0442E, 0xFFF2C29B, 0xFF7A3B1D, 0xFFE8A27F],
    [0xFFC9BDF5, 0xFFFFB02E, 0xFF8D5638, 0xFF17141F, 0xFF7B462C],
    [0xFFF7A8B8, 0xFF0C7A69, 0xFFE9B68F, 0xFFD9791F, 0xFFDE9A78],
    [0xFF9CC7F2, 0xFF1B2038, 0xFFDDA27C, 0xFF3B2A20, 0xFFCB8B66],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final set = _sets[seed % _sets.length].map(Color.new).toList();
    final u = size.shortestSide;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = set[0])
      ..translate(size.width / 2, size.height / 2);
    final fill = Paint();
    // A low sun behind each head.
    canvas.drawCircle(
      Offset(u * 0.2, -u * 0.16),
      u * 0.34,
      fill..color = Color.lerp(set[0], Colors.white, 0.35)!,
    );
    final long = seed.isOdd;
    fill.color = set[3];
    if (long) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-u * 0.26, -u * 0.24, u * 0.26, u * 0.3),
          Radius.circular(u * 0.24),
        ),
        fill,
      );
    }
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(0, u * 0.56),
          width: u * 0.86,
          height: u * 0.6,
        ),
        fill..color = set[1],
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-u * 0.085, u * 0.08, u * 0.085, u * 0.33),
          Radius.circular(u * 0.08),
        ),
        fill..color = set[4],
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(0, -u * 0.03),
          width: u * 0.36,
          height: u * 0.43,
        ),
        fill..color = set[2],
      );
    // Fringe.
    fill.color = set[3];
    final hair = Path()
      ..moveTo(-u * 0.2, -u * 0.01)
      ..cubicTo(-u * 0.27, -u * 0.38, u * 0.27, -u * 0.38, u * 0.2, -u * 0.01)
      ..cubicTo(
        u * 0.17,
        -u * 0.13,
        u * (long ? 0.02 : 0.1),
        -u * 0.17,
        -u * (long ? 0.02 : 0.06),
        -u * 0.16,
      )
      ..cubicTo(-u * 0.12, -u * 0.15, -u * 0.17, -u * 0.1, -u * 0.2, -u * 0.01)
      ..close();
    canvas.drawPath(hair, fill);
    // Closed, content eyes and a small smile.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.013
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xCC1B1320);
    for (final x in [-0.075, 0.075]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(u * x, -u * 0.01),
          width: u * 0.055,
          height: u * 0.035,
        ),
        0.2,
        math.pi - 0.4,
        false,
        line,
      );
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, u * 0.07),
        width: u * 0.1,
        height: u * 0.06,
      ),
      0.3,
      math.pi - 0.6,
      false,
      line,
    );
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.seed != seed;
}

/// Layered hills, used wherever a demo needs a picture.
class Scenery extends StatelessWidget {
  const Scenery(this.seed, {super.key, this.child});
  final int seed;
  final Widget? child;

  static const palettes = [
    [0xFFFFB36B, 0xFFFFE2AE, 0xFFE0633C, 0xFFA63A3A, 0xFF4E2340],
    [0xFF8FD0E8, 0xFFFDF3D0, 0xFF4FA38F, 0xFF2A7468, 0xFF123F45],
    [0xFF3B3F7F, 0xFFF7A6A0, 0xFF6A5BB5, 0xFF43398A, 0xFF1E1B52],
    [0xFFF7C9D4, 0xFFFFF4E3, 0xFFE58AA6, 0xFFB9527D, 0xFF6D2A5B],
    [0xFFB9E3C6, 0xFFFDF8D6, 0xFF7BBF6A, 0xFF3F8F5B, 0xFF1D5546],
  ];

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SceneryPainter(seed),
    child: child ?? const SizedBox.expand(),
  );
}

class _SceneryPainter extends CustomPainter {
  _SceneryPainter(this.seed);
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final set = Scenery.palettes[seed % Scenery.palettes.length]
        .map(Color.new)
        .toList();
    final rect = Offset.zero & size;
    canvas
      ..clipRect(rect)
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [set[0], set[1]],
            stops: const [0, 0.7],
          ).createShader(rect),
      )
      ..drawCircle(
        Offset(size.width * (0.3 + 0.12 * (seed % 4)), size.height * 0.36),
        size.shortestSide * 0.13,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    for (var layer = 0; layer < 3; layer++) {
      final base = size.height * (0.54 + layer * 0.15);
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 40; i++) {
        final x = i / 40;
        final y =
            math.sin(x * (3.2 + layer) + seed * 1.7 + layer * 2.1) * 0.07 +
            math.sin(x * (7.5 - layer) + seed + layer) * 0.028;
        path.lineTo(x * size.width, base + y * size.height);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = set[2 + layer]);
    }
  }

  @override
  bool shouldRepaint(_SceneryPainter old) => old.seed != seed;
}

/// Simple app bar for full-bleed demos.
class DemoBar extends StatelessWidget {
  const DemoBar(
    this.title, {
    super.key,
    this.leading,
    this.trailing,
    this.color,
  });
  final String title;
  final Widget? leading;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Row(
      children: [
        SizedBox(width: leading == null ? 20 : 6),
        ?leading,
        if (leading != null) const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        ?trailing,
        const SizedBox(width: 10),
      ],
    ),
  );
}

/// A glazed vase, for shopping demos.
class Vase extends StatelessWidget {
  const Vase(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _VasePainter(color), child: const SizedBox.expand());
}

class _VasePainter extends CustomPainter {
  _VasePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = math.min(size.width, h * 0.72);
    canvas.translate(size.width / 2, 0);
    double x(double v) => w * v;
    double y(double v) => h * v;
    final body = Path()
      ..moveTo(x(-0.2), y(0.03))
      ..cubicTo(x(-0.12), y(0.16), x(-0.12), y(0.22), x(-0.17), y(0.3))
      ..cubicTo(x(-0.6), y(0.48), x(-0.52), y(0.86), x(-0.22), y(0.98))
      ..lineTo(x(0.22), y(0.98))
      ..cubicTo(x(0.52), y(0.86), x(0.6), y(0.48), x(0.17), y(0.3))
      ..cubicTo(x(0.12), y(0.22), x(0.12), y(0.16), x(0.2), y(0.03))
      ..close();
    canvas
      ..drawPath(body, Paint()..color = color)
      ..save()
      ..clipPath(body)
      // Raw clay below the dip line of the glaze.
      ..drawRect(
        Rect.fromLTRB(-w, y(0.8), w, h),
        Paint()..color = const Color(0xFFE9D3B8),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(x(0.42), y(0.6)),
          width: w * 0.62,
          height: h * 0.9,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.1),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(x(-0.25), y(0.5)),
          width: w * 0.1,
          height: h * 0.22,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      )
      ..restore()
      ..drawOval(
        Rect.fromCenter(
          center: Offset(0, y(0.03)),
          width: w * 0.42,
          height: h * 0.05,
        ),
        Paint()..color = Color.lerp(color, Colors.black, 0.4)!,
      );
  }

  @override
  bool shouldRepaint(_VasePainter old) => old.color != color;
}

/// Rebuilds every frame while [running], with the seconds since it started.
class Clocked extends StatefulWidget {
  const Clocked({super.key, required this.running, required this.builder});
  final bool running;
  final Widget Function(BuildContext context, double seconds) builder;

  @override
  State<Clocked> createState() => _ClockedState();
}

class _ClockedState extends State<Clocked> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _seconds = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (t) => setState(() => _seconds = t.inMicroseconds / 1e6),
    );
    if (widget.running) _ticker.start();
  }

  @override
  void didUpdateWidget(Clocked oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running == widget.running) return;
    _seconds = 0;
    widget.running ? _ticker.start() : _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _seconds);
}

enum FaceKind { love, laugh, wow, sad, cross }

/// Drawn reactions, so the demos do not depend on an emoji font.
class Face extends StatelessWidget {
  const Face(this.kind, {super.key});
  final FaceKind kind;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _FacePainter(kind), child: const SizedBox.expand());
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.kind);
  final FaceKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide;
    canvas.translate(size.width / 2, size.height / 2);
    if (kind == FaceKind.love) {
      final heart = Path()
        ..moveTo(0, u * 0.42)
        ..cubicTo(-u * 0.75, -u * 0.05, -u * 0.4, -u * 0.6, 0, -u * 0.2)
        ..cubicTo(u * 0.4, -u * 0.6, u * 0.75, -u * 0.05, 0, u * 0.42)
        ..close();
      canvas
        ..drawPath(heart, Paint()..color = const Color(0xFFF0385C))
        ..drawOval(
          Rect.fromCenter(
            center: Offset(-u * 0.2, -u * 0.17),
            width: u * 0.16,
            height: u * 0.1,
          ),
          Paint()..color = const Color(0x8CFFFFFF),
        );
      return;
    }
    final skin = kind == FaceKind.cross
        ? const Color(0xFFF26B3A)
        : const Color(0xFFFFC83D);
    const dark = Color(0xFF4A2B12);
    final fill = Paint()..color = dark;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.065
      ..strokeCap = StrokeCap.round
      ..color = dark;
    canvas.drawCircle(Offset.zero, u * 0.47, Paint()..color = skin);
    void eyes(double y, double w, double h) {
      for (final x in [-0.17, 0.17]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(u * x, u * y),
            width: u * w,
            height: u * h,
          ),
          fill,
        );
      }
    }

    switch (kind) {
      case FaceKind.love:
        break;
      case FaceKind.laugh:
        for (final x in [-0.18, 0.18]) {
          canvas.drawPath(
            Path()
              ..moveTo(u * (x - 0.09), -u * 0.05)
              ..quadraticBezierTo(u * x, -u * 0.2, u * (x + 0.09), -u * 0.05),
            line,
          );
        }
        final mouth = Path()
          ..moveTo(-u * 0.27, u * 0.06)
          ..lineTo(u * 0.27, u * 0.06)
          ..cubicTo(
            u * 0.25,
            u * 0.42,
            -u * 0.25,
            u * 0.42,
            -u * 0.27,
            u * 0.06,
          )
          ..close();
        canvas
          ..drawPath(mouth, fill)
          ..save()
          ..clipPath(mouth)
          ..drawCircle(
            Offset(0, u * 0.36),
            u * 0.14,
            Paint()..color = const Color(0xFFF0385C),
          )
          ..restore();
      case FaceKind.wow:
        eyes(-0.1, 0.1, 0.15);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, u * 0.2),
            width: u * 0.2,
            height: u * 0.26,
          ),
          fill,
        );
      case FaceKind.sad:
        eyes(-0.03, 0.09, 0.12);
        canvas
          ..drawPath(
            Path()
              ..moveTo(-u * 0.15, u * 0.26)
              ..quadraticBezierTo(0, u * 0.13, u * 0.15, u * 0.26),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(u * 0.22, u * 0.07)
              ..quadraticBezierTo(u * 0.34, u * 0.24, u * 0.22, u * 0.27)
              ..quadraticBezierTo(u * 0.1, u * 0.24, u * 0.22, u * 0.07),
            Paint()..color = const Color(0xFF4FA8F0),
          );
      case FaceKind.cross:
        eyes(0, 0.09, 0.1);
        canvas
          ..drawLine(
            Offset(-u * 0.28, -u * 0.17),
            Offset(-u * 0.09, -u * 0.09),
            line,
          )
          ..drawLine(
            Offset(u * 0.28, -u * 0.17),
            Offset(u * 0.09, -u * 0.09),
            line,
          )
          ..drawLine(
            Offset(-u * 0.12, u * 0.22),
            Offset(u * 0.12, u * 0.22),
            line,
          );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.kind != kind;
}

/// Invented books, drawn rather than photographed.
class BookCover extends StatelessWidget {
  const BookCover(this.seed, {super.key, this.radius = 4});
  final int seed;
  final double radius;

  static const titles = [
    'The Salt Road',
    'Nine Lanterns',
    'Low Tide',
    'The Quiet Orchard',
    'Paper Boats',
    'Winter Keys',
    'The Map Room',
    'Small Weather',
  ];

  static const _inks = [
    [0xFF21405B, 0xFFF2C879, 0xFFE4572E],
    [0xFFB23A2E, 0xFFFFE3B0, 0xFF511A2B],
    [0xFF2F7F86, 0xFFF4EBD6, 0xFF123F4B],
    [0xFF54703A, 0xFFF6E7B4, 0xFFD9623B],
    [0xFFE9B44C, 0xFF3B2A4A, 0xFFFFF4DC],
    [0xFF5A4A86, 0xFFF3D6C6, 0xFFEFA35C],
    [0xFFEADBC0, 0xFF7A2E2E, 0xFF2E4A4F],
    [0xFFC96F8B, 0xFFFFF0E6, 0xFF4B2142],
  ];

  static List<Color> inks(int seed) => [
    for (final c in _inks[seed % _inks.length]) Color(c),
  ];

  @override
  Widget build(BuildContext context) {
    final ink = inks(seed);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CustomPaint(
        painter: _CoverPainter(seed % _inks.length, ink),
        child: LayoutBuilder(
          builder: (context, box) => Padding(
            padding: EdgeInsets.all(box.maxWidth * 0.1),
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                titles[seed % titles.length],
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontSize: box.maxWidth * 0.155,
                  height: 1.08,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w700,
                  color: ink[1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.kind, this.ink);
  final int kind;
  final List<Color> ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = Paint()..color = ink[1];
    final b = Paint()..color = ink[2];
    canvas.drawRect(Offset.zero & size, Paint()..color = ink[0]);
    switch (kind) {
      case 0:
        canvas.drawCircle(Offset(w * 0.68, h * 0.55), w * 0.17, b);
        for (var i = 0; i < 4; i++) {
          final y = h * (0.7 + i * 0.085);
          canvas.drawPath(
            Path()
              ..moveTo(0, y)
              ..quadraticBezierTo(w * 0.3, y - h * 0.06, w * 0.55, y)
              ..quadraticBezierTo(w * 0.8, y + h * 0.05, w, y - h * 0.02),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.022
              ..color = ink[1],
          );
        }
      case 1:
        for (var i = 0; i < 9; i++) {
          final c = Offset(
            w * (0.24 + 0.26 * (i % 3)),
            h * (0.5 + 0.16 * (i ~/ 3)),
          );
          canvas
            ..drawOval(
              Rect.fromCenter(center: c, width: w * 0.15, height: w * 0.18),
              i == 4 ? a : b,
            )
            ..drawRect(
              Rect.fromCenter(
                center: c - Offset(0, w * 0.11),
                width: w * 0.06,
                height: w * 0.025,
              ),
              a,
            );
        }
      case 2:
        for (var i = 0; i < 5; i++) {
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(w * 0.5, h),
              radius: w * (0.8 - i * 0.15),
            ),
            math.pi,
            math.pi,
            true,
            i.isEven ? b : a,
          );
        }
      case 3:
        for (var i = 0; i < 3; i++) {
          final x = w * (0.24 + 0.27 * i);
          canvas
            ..drawRect(
              Rect.fromLTWH(x - w * 0.015, h * 0.68, w * 0.03, h * 0.22),
              a,
            )
            ..drawCircle(Offset(x, h * (0.62 - 0.04 * (i % 2))), w * 0.13, a)
            ..drawCircle(Offset(x + w * 0.03, h * 0.61), w * 0.03, b);
        }
      case 4:
        for (var i = 0; i < 3; i++) {
          final x = w * (0.3 + 0.18 * i);
          final y = h * (0.86 - 0.15 * i);
          canvas.drawPath(
            Path()
              ..moveTo(x - w * 0.18, y - h * 0.04)
              ..lineTo(x + w * 0.18, y - h * 0.04)
              ..lineTo(x + w * 0.1, y + h * 0.02)
              ..lineTo(x - w * 0.1, y + h * 0.02)
              ..close()
              ..moveTo(x, y - h * 0.14)
              ..lineTo(x + w * 0.11, y - h * 0.05)
              ..lineTo(x - w * 0.11, y - h * 0.05)
              ..close(),
            i == 1 ? a : b,
          );
        }
      case 5:
        for (var i = 0; i < 4; i++) {
          final x = w * (0.2 + 0.2 * i);
          canvas
            ..drawCircle(
              Offset(x, h * 0.55),
              w * 0.065,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = w * 0.035
                ..color = i == 2 ? ink[2] : ink[1],
            )
            ..drawRect(
              Rect.fromLTWH(x - w * 0.016, h * 0.6, w * 0.032, h * 0.26),
              i == 2 ? b : a,
            )
            ..drawRect(
              Rect.fromLTWH(x, h * (0.76 + 0.02 * i), w * 0.065, h * 0.022),
              i == 2 ? b : a,
            );
        }
      case 6:
        for (var i = 0; i < 4; i++) {
          for (var j = 0; j < 4; j++) {
            if ((i * 3 + j * 5) % 4 == 0) continue;
            canvas.drawRect(
              Rect.fromLTWH(
                w * (0.1 + 0.2 * i),
                h * (0.42 + 0.13 * j),
                w * 0.18,
                h * 0.115,
              ),
              (i + j).isEven ? a : b,
            );
          }
        }
      default:
        canvas
          ..drawCircle(Offset(w * 0.38, h * 0.62), w * 0.16, a)
          ..drawCircle(Offset(w * 0.6, h * 0.58), w * 0.2, a)
          ..drawRRect(
            RRect.fromLTRBR(
              w * 0.2,
              h * 0.6,
              w * 0.84,
              h * 0.72,
              Radius.circular(w * 0.1),
            ),
            a,
          );
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTWH(
              w * (0.28 + 0.15 * i),
              h * (0.77 + 0.03 * (i % 2)),
              w * 0.02,
              h * 0.09,
            ),
            b,
          );
        }
    }
    // Hinge of the binding.
    canvas.drawRect(
      Rect.fromLTWH(w * 0.045, 0, w * 0.012, h),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.kind != kind;
}

/// Prose written for the demos.
abstract final class Prose {
  static const orchard =
      'The orchard kept its own hours. By the time the gate had stopped '
      'swinging, the light was already leaving the lower rows, and Ines could '
      'hear pears letting go one after another in the dark.';

  static const pages = [
    'The road ran along the salt pans, white on both sides, so that walking it '
        'felt like crossing a page nobody had written on yet.\n\nTomas counted '
        'the marker stones out loud. At the ninth he stopped, because the ninth '
        'was not where he had left it.',
    'Somebody had moved it a few steps toward the sea. The hollow where it used '
        'to stand was still damp.\n\nHe set down his bag and listened. The wind '
        'had dropped, and a long way off a bell was ringing without any hurry.',
    'By evening he had found three more. Each stood a little closer to the '
        'water than the map allowed.\n\nIt was not theft, he decided. It was '
        'more like someone turning down the corner of a page to find their '
        'place again.',
    'So he turned round and walked them back, one stone at a time, and slept in '
        'the hut with the door open.\n\nIn the morning the ninth stone was wet '
        'again.',
  ];

  static TextStyle style(BuildContext context, [double size = 17]) => TextStyle(
    fontFamily: 'Literata',
    fontSize: size,
    height: 1.5,
    color: Theme.of(context).colorScheme.onSurface,
  );
}

/// Colour schemes for the motion graphics. The last colour is the ground.
enum Tone {
  sunset([
    Color(0xFFE5502B),
    Color(0xFFF2B53C),
    Color(0xFFF6EBD3),
    Color(0xFF17305C),
  ]),
  garden([
    Color(0xFF2F7D5B),
    Color(0xFFF4C95D),
    Color(0xFFF7F0DC),
    Color(0xFF16302B),
  ]),
  berry([
    Color(0xFFD13A6B),
    Color(0xFFF7A48B),
    Color(0xFFFBEDE4),
    Color(0xFF3A1838),
  ]),
  sea([
    Color(0xFF1E7FA6),
    Color(0xFF8AD1C2),
    Color(0xFFF1F3E4),
    Color(0xFF0E2A3F),
  ]);

  const Tone(this.colors);
  final List<Color> colors;

  Color get main => colors[0];
  Color get second => colors[1];
  Color get pale => colors[2];
  Color get ground => colors[3];
}

/// Dart source of a colour.
String hex(Color c) =>
    'Color(0x${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()})';

/// A pond seen from above, with carp circling under the lily pads.
class KoiPond extends StatelessWidget {
  const KoiPond({super.key});

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Clocked(
      running: !MediaQuery.disableAnimationsOf(context),
      builder: (context, t) =>
          CustomPaint(size: Size.infinite, painter: _PondPainter(t)),
    ),
  );
}

class _PondPainter extends CustomPainter {
  const _PondPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final u = size.shortestSide / 360;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          radius: 1.25,
          colors: [Color(0xFF2E8C86), Color(0xFF17605F), Color(0xFF0B3A41)],
        ).createShader(box),
    );
    final random = math.Random(11);
    for (var i = 0; i < 46; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: at,
          width: (10 + random.nextDouble() * 26) * u,
          height: (8 + random.nextDouble() * 18) * u,
        ),
        Paint()
          ..color = Color.lerp(
            const Color(0xFF9CC7AE),
            const Color(0xFF0B3A41),
            random.nextDouble(),
          )!.withValues(alpha: 0.22),
      );
    }
    final c = size.center(Offset.zero);
    _koi(canvas, c + Offset(-10, 6) * u, 104 * u, 0.3, -t * 0.34, u, 0);
    _koi(canvas, c + Offset(24, 14) * u, 92 * u, 2.7, -t * 0.34, u * 0.86, 1);
    _koi(canvas, c + Offset(-6, -20) * u, 138 * u, 4.4, -t * 0.25, u * 1.05, 2);
    _pad(canvas, Offset(size.width * 0.14, size.height * 0.16), 50 * u, 0.6);
    _pad(canvas, Offset(size.width * 0.3, size.height * 0.06), 32 * u, 2.4);
    _pad(canvas, Offset(size.width * 0.89, size.height * 0.84), 58 * u, 3.6);
    _pad(canvas, Offset(size.width * 0.7, size.height * 0.95), 34 * u, 5.2);
    _flower(canvas, Offset(size.width * 0.86, size.height * 0.8), 19 * u);
  }

  void _pad(Canvas canvas, Offset c, double r, double turn) {
    final leaf = Path()
      ..moveTo(0, 0)
      ..arcTo(
        Rect.fromCircle(center: Offset.zero, radius: r),
        0.22,
        math.pi * 2 - 0.44,
        false,
      )
      ..close();
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(turn + math.sin(t * 0.5 + turn) * 0.03);
    canvas.drawPath(
      leaf.shift(Offset(r * 0.06, r * 0.12)),
      Paint()..color = const Color(0x40052024),
    );
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF6FAE5B));
    canvas.clipPath(leaf);
    final vein = Paint()
      ..color = const Color(0xFF8CC673)
      ..strokeWidth = r * 0.035;
    for (var i = 1; i < 9; i++) {
      canvas.drawLine(
        Offset.zero,
        Offset.fromDirection(0.22 + i * (math.pi * 2 - 0.44) / 9, r * 0.86),
        vein,
      );
    }
    canvas.restore();
  }

  void _flower(Canvas canvas, Offset c, double r) {
    for (final (ring, color, reach) in const [
      (8, Color(0xFFF3A9BE), 1.0),
      (7, Color(0xFFF9CBD7), 0.76),
      (5, Color(0xFFFDE9EC), 0.5),
    ]) {
      for (var i = 0; i < ring; i++) {
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(i * math.pi * 2 / ring + ring)
          ..drawOval(
            Rect.fromLTWH(0, -r * 0.24 * reach, r * reach, r * 0.48 * reach),
            Paint()..color = color,
          )
          ..restore();
      }
    }
    canvas.drawCircle(c, r * 0.16, Paint()..color = const Color(0xFFF4C542));
  }

  void _koi(
    Canvas canvas,
    Offset c,
    double r,
    double phase,
    double turn,
    double u,
    int coat,
  ) {
    const n = 18;
    final length = 92 * u;
    Offset spine(double s) {
      // A wave runs down the body and grows towards the tail.
      final sway = math.sin(t * 5 + phase - s * 4.6) * s * s * 6.5 * u;
      final a = phase + turn + s * length / r;
      return c + Offset.fromDirection(a, r + sway);
    }

    double half(double s) =>
        12.5 *
        u *
        math.pow(math.sin(math.pi * math.pow(s * 0.86 + 0.07, 0.62)), 0.8);
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final s = i / n;
      final p = spine(s);
      final d = spine(s + 0.02) - p;
      final normal = Offset(-d.dy, d.dx) / d.distance * half(s);
      left.add(p + normal);
      right.add(p - normal);
    }
    final body = Path()..addPolygon([...left, ...right.reversed], true);
    final head = spine(0), tail = spine(1);
    final back = spine(1.22), away = (spine(1.02) - spine(0.94));
    final side = Offset(-away.dy, away.dx) / away.distance;
    final fan = Path()
      ..moveTo(tail.dx, tail.dy)
      ..quadraticBezierTo(
        tail.dx + side.dx * 6 * u,
        tail.dy + side.dy * 6 * u,
        back.dx + side.dx * 15 * u,
        back.dy + side.dy * 15 * u,
      )
      ..quadraticBezierTo(
        tail.dx + (back.dx - tail.dx) * 0.6,
        tail.dy + (back.dy - tail.dy) * 0.6,
        back.dx - side.dx * 15 * u,
        back.dy - side.dy * 15 * u,
      )
      ..quadraticBezierTo(
        tail.dx - side.dx * 6 * u,
        tail.dy - side.dy * 6 * u,
        tail.dx,
        tail.dy,
      );
    const white = Color(0xFFFBF3E6);
    final coats = [
      const Color(0xFFE8562A),
      const Color(0xFFF0A02F),
      const Color(0xFFD9372B),
    ];
    final fins = Path();
    final wrist = spine(0.27), along = spine(0.4) - spine(0.27);
    final out = Offset(-along.dy, along.dx) / along.distance;
    for (final k in const [-1.0, 1.0]) {
      final root = wrist + out * (k * 9 * u);
      final tip = root + out * (k * 15 * u) + along * 1.05;
      fins
        ..moveTo(root.dx, root.dy)
        ..quadraticBezierTo(
          root.dx + out.dx * k * 14 * u,
          root.dy + out.dy * k * 14 * u,
          tip.dx,
          tip.dy,
        )
        ..quadraticBezierTo(
          root.dx + along.dx * 0.8,
          root.dy + along.dy * 0.8,
          root.dx + along.dx * 0.5,
          root.dy + along.dy * 0.5,
        )
        ..close();
    }
    final shade = Paint()..color = const Color(0x38041E24);
    canvas
      ..drawPath(body.shift(Offset(7, 13) * u), shade)
      ..drawPath(fan.shift(Offset(7, 13) * u), shade)
      ..drawPath(fins, Paint()..color = white.withValues(alpha: 0.72))
      ..drawPath(fan, Paint()..color = white.withValues(alpha: 0.78))
      ..drawPath(body, Paint()..color = coat == 1 ? coats[1] : white)
      ..save()
      ..clipPath(body);
    final patch = Paint()..color = coat == 1 ? white : coats[coat];
    for (final (s, w) in switch (coat) {
      0 => const [(0.12, 15.0), (0.44, 17.0), (0.76, 11.0)],
      1 => const [(0.0, 9.0), (0.97, 8.0)],
      _ => const [(0.02, 11.0), (0.33, 13.0), (0.52, 16.0), (0.84, 9.0)],
    }) {
      canvas.drawCircle(spine(s) + out * (s * 7 - 3) * u, w * u, patch);
    }
    canvas.restore();
    for (final k in const [-1.0, 1.0]) {
      canvas.drawCircle(
        Offset.lerp(head, spine(0.1), 0.75)! + out * (k * 6.4 * u),
        1.7 * u,
        Paint()..color = const Color(0xFF1E2426),
      );
    }
  }

  @override
  bool shouldRepaint(_PondPainter old) => old.t != t;
}

/// Evening sky over reeds, for the flock.
class DuskSky extends StatelessWidget {
  const DuskSky({super.key});

  @override
  Widget build(BuildContext context) =>
      const RepaintBoundary(child: CustomPaint(painter: _DuskPainter()));
}

class _DuskPainter extends CustomPainter {
  const _DuskPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.32, 0.6, 0.8, 1],
          colors: [
            Color(0xFF6E7FA8),
            Color(0xFFB9A3B4),
            Color(0xFFF0B99A),
            Color(0xFFF9D08B),
            Color(0xFFF7B56A),
          ],
        ).createShader(box),
    );
    final sun = Offset(size.width * 0.7, size.height * 0.8);
    canvas
      ..drawCircle(
        sun,
        size.shortestSide * 0.42,
        Paint()
          ..shader =
              const RadialGradient(
                colors: [Color(0xAAFFF1CB), Color(0x00FFF1CB)],
              ).createShader(
                Rect.fromCircle(center: sun, radius: size.shortestSide * 0.42),
              ),
      )
      ..drawCircle(
        sun,
        size.shortestSide * 0.075,
        Paint()..color = const Color(0xFFFFF6DE),
      );
    void land(double top, double sway, Color color, double phase) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 60; i++) {
        final x = i / 60;
        path.lineTo(
          x * size.width,
          size.height *
              (top +
                  sway * math.sin(x * 5 + phase) +
                  sway * 0.4 * math.sin(x * 13 + phase * 2)),
        );
      }
      canvas.drawPath(
        path
          ..lineTo(size.width, size.height)
          ..close(),
        Paint()..color = color,
      );
    }

    land(0.86, 0.012, const Color(0xFFC98E79), 0.4);
    land(0.9, 0.012, const Color(0xFF8C5F68), 2.2);
    land(0.95, 0.008, const Color(0xFF3B2A3C), 4);
    final random = math.Random(3);
    final reed = Paint()
      ..color = const Color(0xFF3B2A3C)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final u = size.shortestSide / 360;
    for (var i = 0; i < 44; i++) {
      final x = math.pow(random.nextDouble(), 1.6) * size.width * 0.75;
      final h = (26 + random.nextDouble() * 74) * u * (1 - x / size.width);
      final lean = (random.nextDouble() - 0.3) * 18 * u;
      final foot = Offset(x, size.height),
          tip = Offset(x + lean, size.height * 0.96 - h);
      canvas.drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy)
          ..quadraticBezierTo(foot.dx, tip.dy + h * 0.4, tip.dx, tip.dy),
        reed..strokeWidth = 1.5 * u,
      );
      if (i % 3 == 0) {
        canvas.drawLine(
          tip,
          tip + Offset(-lean * 0.12, 13 * u),
          reed..strokeWidth = 4.2 * u,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DuskPainter old) => false;
}

/// A meadow at night, for the fireflies.
class NightMeadow extends StatelessWidget {
  const NightMeadow({super.key});

  @override
  Widget build(BuildContext context) =>
      const RepaintBoundary(child: CustomPaint(painter: _MeadowPainter()));
}

class _MeadowPainter extends CustomPainter {
  const _MeadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final u = size.shortestSide / 360;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.45, 0.78, 1],
          colors: [
            Color(0xFF0B1730),
            Color(0xFF16344B),
            Color(0xFF1E4A4C),
            Color(0xFF0F2A2B),
          ],
        ).createShader(box),
    );
    final random = math.Random(14);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
        Offset(
          random.nextDouble() * size.width,
          math.pow(random.nextDouble(), 1.4) * size.height * 0.5,
        ),
        (0.4 + random.nextDouble() * 0.8) * u,
        Paint()
          ..color = const Color(
            0xFFDCE8F2,
          ).withValues(alpha: 0.2 + 0.5 * random.nextDouble()),
      );
    }
    // Two lines of trees, the nearer one darker.
    for (final (base, tall, color, step, seed) in [
      (0.6, 0.2, const Color(0xFF17394A), 17.0, 2),
      (0.68, 0.26, const Color(0xFF102C38), 27.0, 6),
    ]) {
      final r = math.Random(seed);
      final paint = Paint()..color = color;
      final ground = size.height * base;
      canvas.drawRect(Rect.fromLTRB(0, ground, size.width, size.height), paint);
      for (var x = -step * u; x < size.width + step * u; x += step * u) {
        final h = size.height * tall * (0.45 + 0.55 * r.nextDouble());
        final w = step * u * (0.7 + 0.5 * r.nextDouble());
        final cx = x + (r.nextDouble() - 0.5) * step * u;
        final tree = Path();
        for (var k = 0; k < 5; k++) {
          final top = ground - h + h * 0.17 * k;
          final half = w * (0.24 + 0.19 * k);
          tree
            ..moveTo(cx, top)
            ..lineTo(cx + half, top + h * 0.34)
            ..lineTo(cx - half, top + h * 0.34)
            ..close();
        }
        canvas.drawPath(tree..fillType = PathFillType.nonZero, paint);
      }
    }
    final mist = Rect.fromLTRB(
      0,
      size.height * 0.56,
      size.width,
      size.height * 0.86, //
    );
    canvas.drawRect(
      mist,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x0049807C), Color(0x5549807C), Color(0x0049807C)],
        ).createShader(mist),
    );
    for (final (top, count, color, tall) in const [
      (0.8, 150, Color(0xFF14383A), 58.0),
      (0.9, 130, Color(0xFF0A2225), 84.0),
    ]) {
      canvas.drawRect(
        Rect.fromLTRB(0, size.height * (top + 0.04), size.width, size.height),
        Paint()..color = color,
      );
      final blades = Path();
      for (var i = 0; i < count; i++) {
        final x = random.nextDouble() * size.width;
        final y = size.height * (top + 0.05 + random.nextDouble() * 0.06);
        final h = tall * u * (0.4 + 0.6 * random.nextDouble());
        final lean = (random.nextDouble() - 0.42) * h * 0.7;
        final w = 2.1 * u;
        blades
          ..moveTo(x - w, y)
          ..quadraticBezierTo(x - w * 0.4, y - h * 0.6, x + lean, y - h)
          ..quadraticBezierTo(x + w * 0.8, y - h * 0.5, x + w, y)
          ..close();
      }
      canvas.drawPath(blades, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_MeadowPainter old) => false;
}

/// Outline of a heart filling [size].
Path heartPath(Size size) {
  final w = size.width, h = size.height;
  final s = math.min(w, h), x = (w - s) / 2, y = (h - s) / 2;
  Offset p(double a, double b) => Offset(x + a * s, y + b * s);
  final path = Path()..moveTo(p(0.5, 0.94).dx, p(0.5, 0.94).dy);
  void to(Offset a, Offset b, Offset c) =>
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
  to(p(0.2, 0.7), p(0.02, 0.52), p(0.02, 0.32));
  to(p(0.02, 0.02), p(0.4, -0.02), p(0.5, 0.25));
  to(p(0.6, -0.02), p(0.98, 0.02), p(0.98, 0.32));
  to(p(0.98, 0.52), p(0.8, 0.7), p(0.5, 0.94));
  return path..close();
}

/// A crescent and a star filling [size].
Path moonPath(Size size) {
  final s = size.shortestSide;
  final c = size.center(Offset.zero);
  final moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.46)),
    Path()..addOval(
      Rect.fromCircle(center: c + Offset(s * 0.2, -s * 0.1), radius: s * 0.38),
    ),
  );
  final at = c + Offset(s * 0.24, -s * 0.12);
  for (var i = 0; i < 10; i++) {
    final p =
        at +
        Offset.fromDirection(
          -math.pi / 2 + i * math.pi / 5,
          s * (i.isEven ? 0.17 : 0.07),
        );
    i == 0 ? moon.moveTo(p.dx, p.dy) : moon.lineTo(p.dx, p.dy);
  }
  return moon..close();
}

/// Black hills and their reflection, meeting at [horizon].
class LakeShore extends StatelessWidget {
  const LakeShore({super.key, required this.horizon});
  final double horizon;

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _ShorePainter(horizon)));
}

class _ShorePainter extends CustomPainter {
  const _ShorePainter(this.horizon);
  final double horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * horizon;
    Path ridge(double tall, double phase, double rough) {
      final path = Path()..moveTo(0, y);
      for (var i = 0; i <= 90; i++) {
        final x = i / 90;
        final h =
            0.55 +
            0.3 * math.sin(x * 4.2 + phase) +
            0.16 * math.sin(x * 9.7 + phase * 2) +
            rough * math.sin(x * 41 + phase) * math.sin(x * 23);
        path.lineTo(x * size.width, y - h.clamp(0.08, 2) * tall * size.height);
      }
      return path
        ..lineTo(size.width, y)
        ..close();
    }

    for (final (tall, phase, rough, color) in const [
      (0.13, 0.3, 0.05, Color(0xFF0C2230)),
      (0.065, 2.5, 0.09, Color(0xFF050E17)),
    ]) {
      final path = ridge(tall, phase, rough);
      canvas
        ..drawPath(path, Paint()..color = color)
        ..save()
        ..translate(0, y * 1.8)
        ..scale(1, -0.8)
        ..drawPath(path, Paint()..color = color.withValues(alpha: 0.72))
        ..restore();
    }
    canvas.drawRect(
      Rect.fromLTWH(0, y - 0.6, size.width, 1.2),
      Paint()..color = const Color(0x553F8C86),
    );
  }

  @override
  bool shouldRepaint(_ShorePainter old) => old.horizon != horizon;
}

/// Tall trunks fading into green haze.
class Woodland extends StatelessWidget {
  const Woodland({super.key});

  @override
  Widget build(BuildContext context) =>
      const RepaintBoundary(child: CustomPaint(painter: _WoodPainter()));
}

class _WoodPainter extends CustomPainter {
  const _WoodPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final u = size.shortestSide / 360;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3F6B57), Color(0xFF2B5348), Color(0xFF16332F)],
        ).createShader(box),
    );
    const tones = [
      Color(0xFF2F5A4C),
      Color(0xFF21463E),
      Color(0xFF14322E),
      Color(0xFF0A1F1E),
    ];
    for (final (layer, color) in tones.indexed) {
      final random = math.Random(layer * 17 + 5);
      final paint = Paint()..color = color;
      final near = (layer + 1) / tones.length;
      final ground = size.height * (0.72 + 0.075 * layer);
      final step = (30 + 46 * near) * u;
      for (
        var x = step * random.nextDouble();
        x < size.width + step;
        x += step * (0.7 + 0.8 * random.nextDouble())
      ) {
        final w =
            (5 + 17 * near * near) * u * (0.7 + 0.5 * random.nextDouble());
        final lean = (random.nextDouble() - 0.5) * 16 * u;
        canvas.drawPath(
          Path()
            ..moveTo(x + lean - w * 0.4, -10)
            ..lineTo(x + lean + w * 0.4, -10)
            ..quadraticBezierTo(
              x + w * 0.45,
              ground * 0.6,
              x + w * 0.9,
              ground + 14 * u, //
            )
            ..lineTo(x - w * 0.9, ground + 14 * u)
            ..quadraticBezierTo(
              x - w * 0.45,
              ground * 0.6,
              x + lean - w * 0.4,
              -10, //
            )
            ..close(),
          paint,
        );
        for (var b = 0; b < 2; b++) {
          final y = ground * (0.12 + 0.4 * random.nextDouble());
          final way = random.nextBool() ? 1.0 : -1.0;
          canvas.drawPath(
            Path()
              ..moveTo(x + lean * 0.6, y)
              ..quadraticBezierTo(
                x + way * 20 * u,
                y - 8 * u,
                x + way * (28 + 26 * near) * u,
                y - 30 * u * near, //
              ),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.16
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      final floor = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 50; i++) {
        final x = i / 50;
        floor.lineTo(
          x * size.width,
          ground +
              (7 * math.sin(x * 6 + layer * 2) + 4 * math.sin(x * 17 + layer)) *
                  u,
        );
      }
      canvas.drawPath(
        floor
          ..lineTo(size.width, size.height)
          ..close(),
        paint,
      );
      final ferns = Path();
      for (var i = 0; i < 26 * near; i++) {
        final x = random.nextDouble() * size.width;
        for (var blade = -3; blade <= 3; blade++) {
          final l = (12 + 20 * near) * u * (1 - blade.abs() * 0.08);
          final a = -math.pi / 2 + blade * 0.36;
          final tip = Offset(x, ground + 4 * u) + Offset.fromDirection(a, l);
          ferns
            ..moveTo(x - 1.4 * u, ground + 10 * u)
            ..quadraticBezierTo(
              x + blade * 1.5 * u,
              ground - l * 0.6,
              tip.dx,
              tip.dy, //
            )
            ..lineTo(x + 1.4 * u, ground + 10 * u);
        }
      }
      canvas.drawPath(ferns, paint);
      if (layer < 3) {
        final haze = Rect.fromLTRB(
          0,
          ground * 0.62,
          size.width,
          ground + 20 * u,
        );
        canvas.drawRect(
          haze,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x006FA583), Color(0x2E6FA583)],
            ).createShader(haze),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WoodPainter old) => false;
}

/// A fruit bowl in flat, strong colours. Opaque, and good to bend and print.
class StillLife extends StatelessWidget {
  const StillLife({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
    child: CustomPaint(painter: _StillLifePainter(), child: SizedBox.expand()),
  );
}

class _StillLifePainter extends CustomPainter {
  const _StillLifePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..clipRect(box)
      ..drawRect(
        box,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6FC6C9), Color(0xFF2E8C9E)],
          ).createShader(box),
      );
    final u = size.shortestSide / 360;
    // Sun through a window.
    canvas
      ..save()
      ..translate(size.width * 0.12, 0)
      ..skew(-0.35, 0);
    for (var i = 0; i < 2; i++) {
      for (var j = 0; j < 2; j++) {
        canvas.drawRect(
          Rect.fromLTWH((90 + i * 74) * u, (24 + j * 84) * u, 64 * u, 74 * u),
          Paint()..color = const Color(0x59FFF3C4),
        );
      }
    }
    canvas.restore();
    final table = size.height * 0.68;
    canvas.drawRect(
      Rect.fromLTRB(0, table, size.width, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF2B15C), Color(0xFFDE7F3E)],
        ).createShader(Rect.fromLTRB(0, table, size.width, size.height)),
    );
    final c = Offset(size.width / 2, table + 20 * u);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(34 * u, 42 * u),
        width: 300 * u,
        height: 52 * u,
      ),
      Paint()
        ..color = const Color(0x80822F22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u),
    );
    void fruit(Offset at, double r, Color light, Color main, Color dark) {
      final o = c + at * u;
      final ball = Rect.fromCircle(center: o, radius: r * u);
      canvas
        ..drawOval(
          ball,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.45, -0.5),
              radius: 1.15,
              colors: [light, main, dark],
              stops: const [0, 0.5, 1],
            ).createShader(ball),
        )
        ..drawOval(
          Rect.fromCenter(
            center: o + Offset(-r * 0.4, -r * 0.48) * u,
            width: r * 0.42 * u,
            height: r * 0.26 * u,
          ),
          Paint()..color = const Color(0x8CFFFFFF),
        );
    }

    fruit(
      const Offset(-6, -108),
      47,
      const Color(0xFFFFE27A),
      const Color(0xFFF6B92F),
      const Color(0xFFC46E16),
    ); //
    fruit(
      const Offset(66, -80),
      50,
      const Color(0xFFFF9A6B),
      const Color(0xFFE8432F),
      const Color(0xFF8E1730),
    ); //
    fruit(
      const Offset(-70, -78),
      46,
      const Color(0xFFD7EC7E),
      const Color(0xFF86B737),
      const Color(0xFF3C6E28),
    ); //
    for (var i = 0; i < 9; i++) {
      fruit(
        Offset(-22.0 + (i % 4) * 15 + (i ~/ 4) * 7, -84.0 + (i ~/ 4) * 14),
        11,
        const Color(0xFFB08BE8),
        const Color(0xFF6A3FA8),
        const Color(0xFF331A5C),
      );
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx - 4 * u, c.dy - 152 * u)
          ..quadraticBezierTo(
            c.dx + 2 * u,
            c.dy - 176 * u,
            c.dx + 20 * u,
            c.dy - 184 * u, //
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5 * u
          ..color = const Color(0xFF5B3A22),
      )
      ..drawPath(
        Path()
          ..moveTo(c.dx, c.dy - 164 * u)
          ..quadraticBezierTo(
            c.dx + 30 * u,
            c.dy - 196 * u,
            c.dx + 58 * u,
            c.dy - 166 * u, //
          )
          ..quadraticBezierTo(
            c.dx + 28 * u,
            c.dy - 150 * u,
            c.dx,
            c.dy - 164 * u, //
          ),
        Paint()..color = const Color(0xFF3E8E4C),
      );
    // The bowl in front of it all.
    final bowl = Path()
      ..moveTo(c.dx - 128 * u, c.dy - 62 * u)
      ..cubicTo(
        c.dx - 118 * u,
        c.dy + 34 * u,
        c.dx - 56 * u,
        c.dy + 46 * u,
        c.dx,
        c.dy + 46 * u,
      ) //
      ..cubicTo(
        c.dx + 56 * u,
        c.dy + 46 * u,
        c.dx + 118 * u,
        c.dy + 34 * u,
        c.dx + 128 * u,
        c.dy - 62 * u,
      ) //
      ..close();
    final area = bowl.getBounds();
    canvas
      ..drawPath(
        bowl,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFDF6E6), Color(0xFFE7D4BE), Color(0xFF9C6E74)],
            stops: [0.1, 0.55, 1],
          ).createShader(area),
      )
      ..save()
      ..clipPath(bowl);
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(
        Offset(area.left + (16 + i * 28) * u, area.top + 30 * u),
        9 * u,
        Paint()..color = const Color(0xFF1F5F8B),
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(area.left, area.top, area.width, 7 * u),
        Paint()..color = const Color(0xFF1F5F8B),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StillLifePainter old) => false;
}
