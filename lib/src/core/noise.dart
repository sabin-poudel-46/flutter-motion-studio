import 'dart:math' as math;

/// Smooth, seeded gradient noise.
///
/// Neighbouring points get neighbouring values, which is what makes hills,
/// currents and drifting light look grown and not random.
class SmoothNoise {
  /// Creates a field. The same [seed] always gives the same one.
  SmoothNoise([int seed = 1]) {
    final order = List.generate(256, (i) => i)..shuffle(math.Random(seed));
    for (var i = 0; i < 512; i++) {
      _table[i] = order[i & 255];
    }
  }

  final List<int> _table = List.filled(512, 0);

  static double _ease(double t) => t * t * t * (t * (t * 6 - 15) + 10);

  static double _slope(int hash, double x, double y, double z) {
    final h = hash & 15;
    final u = h < 8 ? x : y;
    final v = h < 4 ? y : (h == 12 || h == 14 ? x : z);
    return (h & 1 == 0 ? u : -u) + (h & 2 == 0 ? v : -v);
  }

  /// Value from about -1 to 1. Move [z] to animate the field in place.
  double at(double x, double y, [double z = 0]) {
    final fx = x.floor(), fy = y.floor(), fz = z.floor();
    final i = fx & 255, j = fy & 255, k = fz & 255;
    final dx = x - fx, dy = y - fy, dz = z - fz;
    final u = _ease(dx), v = _ease(dy), w = _ease(dz);
    final p = _table;
    final a = p[i] + j, b = p[i + 1] + j;
    final aa = p[a] + k, ab = p[a + 1] + k;
    final ba = p[b] + k, bb = p[b + 1] + k;
    double mix(double from, double to, double t) => from + (to - from) * t;
    return mix(
      mix(
        mix(_slope(p[aa], dx, dy, dz), _slope(p[ba], dx - 1, dy, dz), u),
        mix(
          _slope(p[ab], dx, dy - 1, dz),
          _slope(p[bb], dx - 1, dy - 1, dz),
          u,
        ),
        v,
      ),
      mix(
        mix(
          _slope(p[aa + 1], dx, dy, dz - 1),
          _slope(p[ba + 1], dx - 1, dy, dz - 1),
          u,
        ),
        mix(
          _slope(p[ab + 1], dx, dy - 1, dz - 1),
          _slope(p[bb + 1], dx - 1, dy - 1, dz - 1),
          u,
        ),
        v,
      ),
      w,
    );
  }
}
