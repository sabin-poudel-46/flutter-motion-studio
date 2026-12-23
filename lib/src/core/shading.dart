import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Loads fragment shaders once and shares them.
abstract final class MotionShaders {
  /// Set to false to see what devices without shader support get.
  static bool enabled = true;

  static final Map<String, ui.FragmentProgram> _ready = {};
  static final Map<String, Future<ui.FragmentProgram?>> _loading = {};

  /// Compiles shaders ahead of the first screen that needs them.
  static Future<void> precache(Iterable<String> names) =>
      Future.wait([for (final name in names) load(name)]);

  /// The program called [name] if it has already loaded.
  static ui.FragmentProgram? peek(String name) => enabled ? _ready[name] : null;

  /// Loads the program called [name], or returns null where it cannot run.
  static Future<ui.FragmentProgram?> load(String name) =>
      _loading[name] ??= _load(name);

  static Future<ui.FragmentProgram?> _load(String name) async {
    // From this package, or from the app's own folder once copied there.
    for (final key in [
      'packages/flutter_motion_studio/shaders/$name.frag',
      'shaders/$name.frag',
    ]) {
      try {
        return _ready[name] = await ui.FragmentProgram.fromAsset(key);
      } on Object {
        continue;
      }
    }
    return null;
  }
}

/// Writes uniforms in the order a shader declares them.
class Uniforms {
  /// Wraps [shader].
  Uniforms(this.shader);

  /// The shader being written to.
  final ui.FragmentShader shader;
  int _next = 0;

  /// Starts over for a new frame.
  void rewind() => _next = 0;

  /// A `float`.
  void number(double v) => shader.setFloat(_next++, v);

  /// A `vec2`.
  void pair(double x, double y) {
    number(x);
    number(y);
  }

  /// A `vec3` holding red, green and blue.
  void color(Color c) {
    number(c.r);
    number(c.g);
    number(c.b);
  }

  /// The sampler at [index].
  void image(int index, ui.Image image) =>
      shader.setImageSampler(index, image, filterQuality: FilterQuality.low);
}

/// Fills its box with a fragment shader.
///
/// [fallback] is painted until the shader is ready, and for good where shaders
/// are not available.
class ShaderCanvas extends StatefulWidget {
  /// Creates a canvas painted by the shader called [name].
  const ShaderCanvas({
    super.key,
    required this.name,
    required this.uniforms,
    required this.fallback,
    this.repaint,
  });

  /// File name in the `shaders` folder, without the extension.
  final String name;

  /// Sets every uniform after the leading `vec2` size.
  final void Function(Uniforms u, Size size) uniforms;

  /// Simpler picture for devices without shaders.
  final void Function(Canvas canvas, Size size) fallback;

  /// When to paint again.
  final Listenable? repaint;

  @override
  State<ShaderCanvas> createState() => _ShaderCanvasState();
}

class _ShaderCanvasState extends State<ShaderCanvas> {
  Uniforms? _uniforms;

  @override
  void initState() {
    super.initState();
    _obtain();
  }

  void _obtain() {
    final ready = MotionShaders.peek(widget.name);
    if (ready != null) {
      _uniforms = Uniforms(ready.fragmentShader());
    } else if (MotionShaders.enabled) {
      unawaited(
        MotionShaders.load(widget.name).then((program) {
          if (!mounted || program == null) return;
          setState(() => _uniforms = Uniforms(program.fragmentShader()));
        }),
      );
    }
  }

  @override
  void dispose() {
    _uniforms?.shader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _ShaderPainter(widget, _uniforms),
    ),
  );
}

class _ShaderPainter extends CustomPainter {
  _ShaderPainter(this.canvas, this.uniforms) : super(repaint: canvas.repaint);
  final ShaderCanvas canvas;
  final Uniforms? uniforms;

  @override
  void paint(Canvas target, Size size) {
    if (size.isEmpty) return;
    final u = uniforms;
    if (u == null) {
      target
        ..save()
        ..clipRect(Offset.zero & size);
      canvas.fallback(target, size);
      target.restore();
      return;
    }
    u
      ..rewind()
      ..pair(size.width, size.height);
    canvas.uniforms(u, size);
    target.drawRect(Offset.zero & size, Paint()..shader = u.shader);
  }

  @override
  bool shouldRepaint(_ShaderPainter old) => true;
}

/// Paints a picture of a widget in place of the widget.
///
/// The picture may be bent, cut up or run through a shader. The child keeps its
/// layout, its gestures and its semantics.
abstract class CapturePainter {
  /// Creates a painter that runs again whenever [repaint] notifies.
  const CapturePainter({this.repaint});

  /// When to paint again.
  final Listenable? repaint;

  /// Whether to take over. While false the child is painted as usual.
  bool get active => true;

  /// Whether to take a new picture every frame, for a child that moves.
  bool get live => false;

  /// Draws [image], a picture of the child at [pixelRatio].
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio);
}

/// Hands a picture of [child] to a [CapturePainter].
class CapturedChild extends SingleChildRenderObjectWidget {
  /// Creates a widget that lets [painter] draw its child.
  const CapturedChild({super.key, required this.painter, required super.child});

  /// Draws the picture.
  final CapturePainter painter;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCaptured(painter, MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCaptured)
        ..painter = painter
        ..pixelRatio = MediaQuery.devicePixelRatioOf(context);
}

class _RenderCaptured extends RenderProxyBox {
  _RenderCaptured(this._painter, this._pixelRatio);

  CapturePainter _painter;
  set painter(CapturePainter value) {
    if (attached && value.repaint != _painter.repaint) {
      _painter.repaint?.removeListener(markNeedsPaint);
      value.repaint?.addListener(markNeedsPaint);
    }
    _painter = value;
    markNeedsPaint();
  }

  double _pixelRatio;
  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    _forget();
    markNeedsPaint();
  }

  ui.Image? _image;
  Size? _taken;

  void _forget() {
    _image?.dispose();
    _image = null;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _painter.repaint?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _painter.repaint?.removeListener(markNeedsPaint);
    _forget();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    if (!_painter.active) {
      _forget();
      super.paint(context, offset);
      return;
    }
    if (_painter.live || _taken != size) _forget();
    _image ??= _capture();
    _taken = size;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _painter.paint(canvas, size, _image!, _pixelRatio);
    canvas.restore();
  }

  ui.Image _capture() {
    final layer = OffsetLayer();
    final context = PaintingContext(layer, Offset.zero & size);
    super.paint(context, Offset.zero);
    // Snapshotting in the framework ends its recording the same way.
    // ignore: invalid_use_of_protected_member
    context.stopRecordingIfNeeded();
    final image = layer.toImageSync(
      Offset.zero & size,
      pixelRatio: _pixelRatio,
    );
    layer.dispose();
    return image;
  }
}

/// Runs a picture of [child] through a fragment shader.
///
/// The shader receives the size in logical pixels, then whatever [uniforms]
/// sets, and the picture as its first sampler. The child keeps its layout,
/// gestures and semantics.
class ShaderEffect extends StatefulWidget {
  /// Creates an effect over [child].
  const ShaderEffect({
    super.key,
    required this.name,
    required this.uniforms,
    required this.fallback,
    required this.child,
    this.repaint,
    this.active,
    this.live = false,
  });

  /// File name of the shader without its extension.
  final String name;

  /// Sets the uniforms after the size.
  final void Function(Uniforms u, Size size) uniforms;

  /// Paints the picture where shaders are not available. The canvas is clipped.
  final void Function(Canvas canvas, Size size, ui.Image image) fallback;

  /// When to paint again.
  final Listenable? repaint;

  /// Whether the effect does anything right now. Always, when left out.
  final bool Function()? active;

  /// Whether the child moves and has to be captured for every frame.
  final bool live;

  /// The picture.
  final Widget child;

  @override
  State<ShaderEffect> createState() => _ShaderEffectState();
}

class _ShaderEffectState extends State<ShaderEffect> {
  Uniforms? _uniforms;

  @override
  void initState() {
    super.initState();
    MotionShaders.load(widget.name).then((program) {
      if (!mounted || program == null || !MotionShaders.enabled) return;
      setState(() => _uniforms = Uniforms(program.fragmentShader()));
    });
  }

  @override
  void dispose() {
    _uniforms?.shader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CapturedChild(
    painter: _EffectPainter(widget, _uniforms),
    child: widget.child,
  );
}

class _EffectPainter extends CapturePainter {
  _EffectPainter(this.effect, this.uniforms) : super(repaint: effect.repaint);
  final ShaderEffect effect;
  final Uniforms? uniforms;

  @override
  bool get active => effect.active?.call() ?? true;

  @override
  bool get live => effect.live;

  @override
  void paint(Canvas canvas, Size size, ui.Image image, double pixelRatio) {
    final box = Offset.zero & size;
    final u = uniforms;
    if (u == null) {
      canvas
        ..save()
        ..clipRect(box);
      effect.fallback(canvas, size, image);
      canvas.restore();
      return;
    }
    u
      ..rewind()
      ..pair(size.width, size.height);
    effect.uniforms(u, size);
    u.image(0, image);
    canvas.drawRect(box, Paint()..shader = u.shader);
  }
}

/// Draws all of [image] into [box].
void paintWhole(Canvas canvas, ui.Image image, Rect box, [Paint? paint]) =>
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      box,
      (paint ?? Paint())..filterQuality = FilterQuality.medium,
    );
