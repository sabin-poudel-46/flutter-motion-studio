import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion.dart';

/// Pages you turn by their corner. The fold is where real paper would fold for
/// the place your finger is.
class PageCurl extends StatefulWidget {
  /// Creates a stack of pages.
  const PageCurl({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.index,
    required this.onChanged,
    this.paperColor,
    this.backColor,
    this.threshold = 0.3,
    this.tapToTurn = true,
    this.duration = const Duration(milliseconds: 620),
  });

  /// Number of pages.
  final int itemCount;

  /// Builds a page. Only the visible page and the one being turned are built.
  final IndexedWidgetBuilder itemBuilder;

  /// Page on show. Moving it by one turns the page; further jumps.
  final int index;

  /// Called when a page has been turned.
  final ValueChanged<int> onChanged;

  /// Paper colour. Defaults to surface.
  final Color? paperColor;

  /// Colour of the back of a turning page. Defaults to a shade of the paper.
  final Color? backColor;

  /// Share of a turn after which letting go completes it.
  final double threshold;

  /// Whether tapping the right or left third turns a page.
  final bool tapToTurn;

  /// Length of a whole turn.
  final Duration duration;

  @override
  State<PageCurl> createState() => _PageCurlState();
}

class _PageCurlState extends State<PageCurl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle;

  late int _shown = widget.index;

  /// The page being lifted, always the upper one of the two on show.
  int? _lifted;
  bool _commit = false;

  /// Where the lifted corner is.
  final ValueNotifier<Offset> _corner = ValueNotifier(Offset.zero);
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _arc = 0;
  Size _size = Size.zero;
  bool _top = false;
  Offset _grab = Offset.zero;
  bool _undecided = false;

  Offset get _home => Offset(_size.width, _top ? 0 : _size.height);
  Offset get _over => Offset(-_size.width, _top ? 0 : _size.height);

  /// Share of the turn that is done, judged by the corner.
  double get _progress =>
      ((_size.width - _corner.value.dx) / (2 * math.max(1, _size.width))).clamp(
        0,
        1,
      );

  @override
  void initState() {
    super.initState();
    // Not lazily: a book closed unread would first ask for it in dispose.
    _settle = AnimationController(vsync: this)
      ..addListener(_follow)
      ..addStatusListener((s) {
        if (s.isCompleted) _land();
      });
  }

  @override
  void didUpdateWidget(PageCurl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index || widget.index == _shown) return;
    final by = widget.index - _shown;
    if (by.abs() == 1 &&
        _lifted == null &&
        _size.width > 0 &&
        !Motion.reduced(context)) {
      _turn(forward: by > 0, report: false);
    } else {
      _settle.stop();
      _lifted = null;
      _shown = widget.index;
    }
  }

  bool _report = true;

  void _turn({required bool forward, bool report = true}) {
    if (_lifted != null) _land();
    final next = _shown + (forward ? 1 : -1);
    if (next < 0 || next >= widget.itemCount) return;
    if (Motion.reduced(context)) {
      setState(() => _shown = next);
      if (report) widget.onChanged(next);
      return;
    }
    _report = report;
    _top = false;
    _corner.value = forward ? _home : _over;
    setState(() => _lifted = forward ? _shown : next);
    _release(complete: true, forward: forward, arc: 0.16);
  }

  void _release({
    required bool complete,
    required bool forward,
    double arc = 0,
  }) {
    _commit = complete;
    _forward = forward;
    _from = _corner.value;
    _to = forward == complete ? _over : _home;
    _arc = arc;
    final way = (_to - _from).distance / (2 * math.max(1, _size.width));
    _settle.duration = widget.duration * math.max(0.3, way);
    if (Motion.reduced(context)) {
      _land();
    } else {
      _settle.forward(from: 0);
    }
  }

  bool _forward = true;

  void _follow() {
    final t = Curves.easeInOutSine.transform(_settle.value);
    final lift = math.sin(t * math.pi) * _arc * _size.height;
    _corner.value = _reach(
      Offset.lerp(_from, _to, t)! + Offset(0, _top ? lift : -lift),
    );
  }

  /// Paper does not stretch: the corner stays within reach of the spine.
  Offset _reach(Offset p) {
    final near = Offset(0, _home.dy);
    final far = Offset(0, _size.height - _home.dy);
    final diagonal = math.sqrt(
      _size.width * _size.width + _size.height * _size.height,
    );
    for (final (pin, length) in [(near, _size.width), (far, diagonal)]) {
      final d = p - pin;
      if (d.distance > length) p = pin + d * (length / d.distance);
    }
    return p;
  }

  void _land() {
    _settle.stop();
    if (_lifted == null) return;
    final next = _shown + (_forward ? 1 : -1);
    setState(() {
      _lifted = null;
      if (_commit) _shown = next;
    });
    if (_commit && _report) widget.onChanged(next);
    _report = true;
  }

  void _start(DragStartDetails d) {
    if (_lifted != null) _land();
    _grab = d.localPosition;
    _undecided = true;
  }

  void _drag(DragUpdateDetails d) {
    final by = d.localPosition - _grab;
    if (_undecided) {
      if (by.dx.abs() < 1) return;
      final forward = by.dx < 0;
      final next = _shown + (forward ? 1 : -1);
      if (next < 0 || next >= widget.itemCount) return;
      _undecided = false;
      _forward = forward;
      _commit = false;
      _report = true;
      _top = _grab.dy < _size.height * 0.35;
      setState(() => _lifted = forward ? _shown : next);
    }
    if (_lifted == null || _settle.isAnimating) return;
    final w = _size.width;
    // The whole turn fits into the way the finger has left.
    final room = math.max(w * 0.5, _forward ? _grab.dx : w - _grab.dx);
    final start = _forward ? _home : _over;
    _corner.value = _reach(start + Offset(by.dx * 2 * w / room, by.dy * 0.7));
  }

  void _end(double velocity) {
    _undecided = false;
    if (_lifted == null || _settle.isAnimating) return;
    final done = _forward ? _progress : 1 - _progress;
    final flung = _forward ? velocity < -350 : velocity > 350;
    final back = _forward ? velocity > 350 : velocity < -350;
    _release(
      complete: !back && (flung || done > widget.threshold),
      forward: _forward,
    );
  }

  @override
  void dispose() {
    _settle.dispose();
    _corner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paper = widget.paperColor ?? Theme.of(context).colorScheme.surface;
    final back =
        widget.backColor ?? Color.lerp(paper, const Color(0xFF7A6A55), 0.1)!;
    Widget page(int i) => RepaintBoundary(
      key: ValueKey(i),
      child: ColoredBox(
        color: paper,
        child: SizedBox.expand(child: widget.itemBuilder(context, i)),
      ),
    );
    final last = widget.itemCount - 1;
    final lifted = _lifted;
    return Semantics(
      container: true,
      value: 'Page ${_shown + 1} of ${widget.itemCount}',
      increasedValue: _shown < last
          ? 'Page ${_shown + 2} of ${widget.itemCount}'
          : null,
      decreasedValue: _shown > 0 ? 'Page $_shown of ${widget.itemCount}' : null,
      onIncrease: _shown < last ? () => _turn(forward: true) : null,
      onDecrease: _shown > 0 ? () => _turn(forward: false) : null,
      child: LayoutBuilder(
        builder: (context, box) {
          _size = box.biggest;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: !widget.tapToTurn
                ? null
                : (d) {
                    final x = d.localPosition.dx / _size.width;
                    if (x > 0.66) _turn(forward: true);
                    if (x < 0.34) _turn(forward: false);
                  },
            onHorizontalDragStart: _start,
            onHorizontalDragUpdate: _drag,
            onHorizontalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
            onHorizontalDragCancel: () => _end(0),
            child: ClipRect(
              child: lifted == null
                  ? page(_shown.clamp(0, math.max(0, last)))
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        ExcludeSemantics(child: page(lifted + 1)),
                        CustomPaint(painter: _UnderShadow(_corner, top: _top)),
                        ClipPath(
                          clipper: _FlatClipper(_corner, top: _top),
                          child: page(lifted),
                        ),
                        CustomPaint(
                          painter: _FlapPainter(_corner, back, top: _top),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// The crease: every point as far from the corner's home as from the corner.
class _Fold {
  _Fold(this.corner, Size size, {required bool top})
    : home = Offset(size.width, top ? 0 : size.height),
      page = [
        Offset.zero,
        Offset(size.width, 0),
        Offset(size.width, size.height),
        Offset(0, size.height),
      ];

  final Offset corner;
  final Offset home;
  final List<Offset> page;

  Offset get _way => home - corner;
  double get length => _way.distance;
  Offset get normal => length < 0.01 ? const Offset(1, 0) : _way / length;
  Offset get middle => (home + corner) / 2;

  double side(Offset p) {
    final d = p - middle;
    return d.dx * normal.dx + d.dy * normal.dy;
  }

  Offset mirror(Offset p) => p - normal * (2 * side(p));

  /// The part of the page on one side of the crease.
  List<Offset> cut({required bool lifted}) {
    final sign = lifted ? 1.0 : -1.0;
    final out = <Offset>[];
    for (var i = 0; i < page.length; i++) {
      final a = page[i];
      final b = page[(i + 1) % page.length];
      final da = side(a) * sign;
      final db = side(b) * sign;
      if (da >= 0) out.add(a);
      if (da * db < 0) out.add(Offset.lerp(a, b, da / (da - db))!);
    }
    return out;
  }
}

class _FlatClipper extends CustomClipper<Path> {
  _FlatClipper(this.corner, {required this.top}) : super(reclip: corner);
  final ValueNotifier<Offset> corner;
  final bool top;

  @override
  Path getClip(Size size) {
    final fold = _Fold(corner.value, size, top: top);
    if (fold.length < 0.5) return Path()..addRect(Offset.zero & size);
    final flat = fold.cut(lifted: false);
    return flat.length < 3 ? Path() : (Path()..addPolygon(flat, true));
  }

  @override
  bool shouldReclip(_FlatClipper old) => old.corner != corner || old.top != top;
}

/// Shade the lifted page throws on the one below.
class _UnderShadow extends CustomPainter {
  _UnderShadow(this.corner, {required this.top}) : super(repaint: corner);
  final ValueNotifier<Offset> corner;
  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    final fold = _Fold(corner.value, size, top: top);
    if (fold.length < 0.5) return;
    final reach = math.min(46.0, fold.length * 0.3) + 0.1;
    // Fades as the page comes to lie flat on the other side.
    final open = ((corner.value.dx + size.width) / (size.width * 0.5)).clamp(
      0.0,
      1.0,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _along(
          fold.middle,
          fold.normal,
          reach,
          [
            Colors.black.withValues(alpha: 0.34 * open),
            Colors.black.withValues(alpha: 0.1 * open),
            Colors.black.withValues(alpha: 0),
          ],
          const [0, 0.4, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_UnderShadow old) => old.top != top;
}

/// A gradient that runs from [from] in [direction] for [length].
Shader _along(
  Offset from,
  Offset direction,
  double length,
  List<Color> colors,
  List<double> stops,
) {
  final to = from + direction * length;
  final box = Rect.fromPoints(from, to).inflate(1);
  Alignment at(Offset p) => Alignment(
    (p.dx - box.center.dx) / (box.width / 2),
    (p.dy - box.center.dy) / (box.height / 2),
  );
  return LinearGradient(
    begin: at(from),
    end: at(to),
    colors: colors,
    stops: stops,
  ).createShader(box);
}

/// The back of the page, folded over.
class _FlapPainter extends CustomPainter {
  _FlapPainter(this.corner, this.back, {required this.top})
    : super(repaint: corner);
  final ValueNotifier<Offset> corner;
  final Color back;
  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    final fold = _Fold(corner.value, size, top: top);
    if (fold.length < 0.5) return;
    final lifted = fold.cut(lifted: true);
    if (lifted.length < 3) return;
    final flap = Path()
      ..addPolygon([for (final p in lifted) fold.mirror(p)], true);
    final wide = math.max(1.0, fold.length / 2);
    Color shade(double by) => Color.lerp(back, Colors.black, by)!;
    canvas
      ..drawShadow(flap, Colors.black, math.min(9, fold.length * 0.05), false)
      ..drawPath(
        flap,
        Paint()
          // Rounds off at the crease, then lies flat towards the free edge.
          ..shader = _along(
            fold.middle,
            -fold.normal,
            wide,
            [
              shade(0.2),
              Color.lerp(back, Colors.white, 0.55)!,
              back,
              shade(0.05),
            ],
            const [0, 0.17, 0.45, 1],
          ),
      );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => old.back != back || old.top != top;
}
