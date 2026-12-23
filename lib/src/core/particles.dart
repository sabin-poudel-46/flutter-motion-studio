import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Look of a particle.
enum ParticleShape {
  /// A crisp disc.
  dot,

  /// A bright core that falls off softly. Meant for additive blending.
  glow,

  /// A square, for chips and pixels.
  square,
}

/// A fixed set of particles stored in flat arrays and drawn in one call.
///
/// Nothing is allocated while it runs. Move the particles however you like by
/// writing to the arrays, then call [draw].
class ParticlePool {
  /// Creates room for [count] particles.
  ParticlePool(this.count)
    : x = Float32List(count),
      y = Float32List(count),
      vx = Float32List(count),
      vy = Float32List(count),
      size = Float32List(count),
      alpha = Float32List(count),
      color = Int32List(count),
      _transforms = Float32List(count * 4),
      _rects = Float32List(count * 4),
      _tints = Int32List(count);

  /// Number of particles.
  final int count;

  /// Positions.
  final Float32List x, y;

  /// Velocities, for the owner's use.
  final Float32List vx, vy;

  /// Diameters.
  final Float32List size;

  /// Opacities from 0 to 1. Particles at zero are skipped.
  final Float32List alpha;

  /// Colours as ARGB. The alpha channel is replaced by [alpha].
  final Int32List color;

  final Float32List _transforms, _rects;
  final Int32List _tints;

  static const double _cell = 64;
  static ui.Image? _sprites;

  /// The three shapes side by side, drawn once and shared by every pool.
  static ui.Image get _sheet => _sprites ??= () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const r = _cell / 2;
    const white = Color(0xFFFFFFFF);
    canvas
      ..drawCircle(const Offset(r, r), r - 2, Paint()..color = white)
      ..drawCircle(
        const Offset(_cell + r, r),
        r - 1,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(_cell + r, r),
            r - 1,
            [
              white,
              white.withValues(alpha: 0.62),
              white.withValues(alpha: 0.2),
              white.withValues(alpha: 0.05),
              white.withValues(alpha: 0),
            ],
            const [0, 0.14, 0.34, 0.64, 1],
          ),
      )
      ..drawRect(
        const Rect.fromLTWH(_cell * 2 + 2, 2, _cell - 4, _cell - 4),
        Paint()..color = white,
      );
    final picture = recorder.endRecording();
    final image = picture.toImageSync((_cell * 3).toInt(), _cell.toInt());
    picture.dispose();
    return image;
  }();

  /// Draws every visible particle.
  void draw(
    Canvas canvas, {
    ParticleShape shape = ParticleShape.dot,
    BlendMode blend = BlendMode.srcOver,
  }) {
    var n = 0;
    final left = shape.index * _cell;
    for (var i = 0; i < count; i++) {
      final a = alpha[i];
      if (a <= 0.004 || size[i] <= 0) continue;
      final s = size[i] / (_cell - 4);
      final o = n * 4;
      _transforms[o] = s;
      _transforms[o + 1] = 0;
      _transforms[o + 2] = x[i] - s * _cell / 2;
      _transforms[o + 3] = y[i] - s * _cell / 2;
      _rects[o] = left;
      _rects[o + 1] = 0;
      _rects[o + 2] = left + _cell;
      _rects[o + 3] = _cell;
      _tints[n] =
          ((a.clamp(0.0, 1.0) * 255).round() << 24) | (color[i] & 0xFFFFFF);
      n++;
    }
    if (n == 0) return;
    canvas.drawRawAtlas(
      _sheet,
      Float32List.sublistView(_transforms, 0, n * 4),
      Float32List.sublistView(_rects, 0, n * 4),
      Int32List.sublistView(_tints, 0, n),
      BlendMode.modulate,
      null,
      Paint()
        ..blendMode = blend
        ..filterQuality = FilterQuality.medium,
    );
  }
}
