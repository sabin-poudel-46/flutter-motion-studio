#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uSides;
uniform float uTurn;
uniform vec2 uLook;
uniform float uZoom;
uniform float uFacets;
uniform sampler2D uImage;

out vec4 fragColor;

vec3 child(vec2 uv) {
  // Mirrored at its borders, so that there is always more to look at.
  uv = abs(mod(uv + 1.0, 2.0) - 1.0);
  uv = clamp(uv, vec2(0.002), vec2(0.998));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uImage, uv).rgb;
}

void main() {
  vec2 p = FlutterFragCoord().xy - uSize * 0.5;
  float unit = max(uSize.x, uSize.y) * 0.5;
  vec2 q = p / unit;
  float wedge = 3.14159265 / uSides;

  float light = 1.0;
  float r = length(q);
  float a = atan(q.y, q.x) + uTurn * 0.35;
  // Fold the circle into one wedge between two mirrors.
  a = mod(a, wedge * 2.0);
  float side = step(wedge, a);
  a = mix(a, wedge * 2.0 - a, side);
  q = vec2(cos(a), sin(a)) * r;

  // The third mirror closes the triangle and repeats it outwards.
  float wall = 0.52;
  for (int i = 0; i < 3; i++) {
    float beyond = q.x - wall;
    if (beyond > 0.0) {
      q.x = wall - beyond;
      light *= 0.93;
      float b = atan(q.y, q.x);
      b = abs(b);
      b = mod(b, wedge * 2.0);
      b = b > wedge ? wedge * 2.0 - b : b;
      q = vec2(cos(b), sin(b)) * length(q);
    }
  }

  // What lies at the end of the tube turns on its own.
  float s = sin(uTurn);
  float c = cos(uTurn);
  vec2 look = mat2(c, s, -s, c) * (q - vec2(0.22, 0.09)) / uZoom + uLook;
  vec3 color = child(look);

  // Mirrors are not perfect: each facet has its own brightness and an edge.
  light *= 1.0 - 0.1 * side * uFacets;
  float seam = min(min(a, wedge - a) * r, abs(q.x - wall)) * unit;
  light += 0.16 * uFacets * smoothstep(1.6, 0.0, seam);
  light *= 1.0 - 0.45 * smoothstep(0.55, 1.35, r);
  fragColor = vec4(clamp(color * light, 0.0, 1.0), 1.0);
}
