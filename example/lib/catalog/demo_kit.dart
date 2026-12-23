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
