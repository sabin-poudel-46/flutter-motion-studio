import 'dart:math' as math;

/// A small camera for scenes painted in three dimensions.
///
/// Results are left in fields instead of being returned, so projecting
/// thousands of points allocates nothing. X points right, y down and z towards
/// the viewer.
class Camera3 {
  /// Creates a camera [distance] away. Closer means stronger perspective.
  Camera3({this.distance = 900});

  /// Distance from the eye to the centre of the scene.
  double distance;

  double _a = 1, _b = 0, _c = 0;
  double _d = 0, _e = 1, _f = 0;
  double _g = 0, _h = 0, _i = 1;

  /// Rotated position from the last [turn] or [project].
  double x = 0, y = 0, z = 0;

  /// Position on screen, relative to the centre, from the last [project].
  double sx = 0, sy = 0;

  /// Magnification at the last projected point.
  double scale = 1;

  /// Turns the scene: [yaw] about the upright axis, then [pitch], then [roll].
  void aim(double yaw, double pitch, [double roll = 0]) {
    final cy = math.cos(yaw), sy = math.sin(yaw);
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final cr = math.cos(roll), sr = math.sin(roll);
    // Rows of roll * pitch * yaw.
    final d0 = sp * sy, d1 = cp, d2 = -sp * cy;
    _a = cr * cy - sr * d0;
    _b = -sr * d1;
    _c = cr * sy - sr * d2;
    _d = sr * cy + cr * d0;
    _e = cr * d1;
    _f = sr * sy + cr * d2;
    _g = -cp * sy;
    _h = sp;
    _i = cp * cy;
  }

  /// Rotates a point or a direction.
  void turn(double px, double py, double pz) {
    x = _a * px + _b * py + _c * pz;
    y = _d * px + _e * py + _f * pz;
    z = _g * px + _h * py + _i * pz;
  }

  /// Rotates a point and projects it onto the screen.
  void project(double px, double py, double pz) {
    turn(px, py, pz);
    scale = distance / math.max(1, distance - z);
    sx = x * scale;
    sy = y * scale;
  }
}

/// Orientation that follows a drag, keeps spinning and slows down.
class Spin {
  /// Creates an orientation.
  Spin({this.yaw = 0, this.pitch = 0});

  /// Turn about the upright axis, in radians.
  double yaw;

  /// Tilt, in radians.
  double pitch;

  /// Turning speed left over from the last flick.
  double yawRate = 0, pitchRate = 0;

  /// Whether a finger is holding it.
  bool held = false;

  /// Follows a finger that moved by [dx], [dy] pixels.
  void drag(double dx, double dy) {
    yaw += dx * 0.009;
    pitch = (pitch - dy * 0.009).clamp(-1.35, 1.35);
  }

  /// Lets go at the given speed in pixels per second.
  void fling(double vx, double vy) {
    held = false;
    yawRate = (vx * 0.009).clamp(-9.0, 9.0);
    pitchRate = (-vy * 0.009).clamp(-6.0, 6.0);
  }

  /// Moves on by [dt] seconds, easing towards [idle] and back to [level].
  void step(double dt, {double idle = 0, double level = 0}) {
    if (held) return;
    final drag = math.exp(-1.5 * dt);
    yawRate = idle + (yawRate - idle) * drag;
    pitchRate = pitchRate * drag + (level - pitch) * 2.2 * dt;
    yaw += yawRate * dt;
    pitch = (pitch + pitchRate * dt).clamp(-1.35, 1.35);
  }
}
