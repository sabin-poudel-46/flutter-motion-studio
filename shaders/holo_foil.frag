#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec2 uTilt;
uniform float uIntensity;
uniform float uPattern;
uniform float uScale;
uniform float uRadius;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 345.45));
  p += dot(p, p + 34.345);
  return fract(p.x * p.y);
}

// Colours of light through a grating: smooth, bright and never muddy.
vec3 spectrum(float t) {
  vec3 c = 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
  return c * c * 0.75 + c * 0.25;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  vec2 q = frag / uScale;

  // Which way the grooves run at this point, and how the foil is stamped.
  float groove;
  float stamp;
  if (uPattern < 0.5) {
    groove = (uv.x * 0.7 + uv.y) * 1.5;
    float lines = 0.5 + 0.5 * sin((q.x + q.y * 0.55) * 1.7);
    stamp = 0.55 + 0.45 * lines;
  } else if (uPattern < 1.5) {
    // Overlapping scales, each a small mirror with a direction of its own. The
    // frontmost circle that covers this point is the one that shows.
    vec2 p = q * 0.3;
    float top = floor((p.y + 0.5) / 0.25);
    vec2 cell = vec2(0.0);
    float d = 1.0;
    for (int i = 0; i < 4; i++) {
      float row = top - float(i);
      float x = p.x + mod(row, 2.0) * 0.5;
      float away = length(vec2(fract(x) - 0.5, p.y - row * 0.25));
      if (d > 0.5 && away <= 0.5) {
        d = away;
        cell = vec2(floor(x), row);
      }
    }
    groove = uv.x * 0.5 + uv.y * 0.9 + hash(cell) * 0.16 + d * 0.35;
    stamp = 0.45 + 0.55 * smoothstep(0.05, 0.44, d) * smoothstep(0.5, 0.46, d);
  } else {
    // Rays from a point below the middle.
    vec2 v = uv - vec2(0.5, 0.42);
    v.x *= uSize.x / uSize.y;
    float a = atan(v.y, v.x);
    groove = length(v) * 1.6 + 0.12 * sin(a * 24.0);
    stamp = 0.5 + 0.5 * pow(0.5 + 0.5 * cos(a * 24.0), 2.0);
  }

  float phase = groove + uTilt.x * 0.9 + uTilt.y * 0.65;
  vec3 color = spectrum(phase);
  // Foil only flares near the mirror angle: a broad band that crosses the card.
  float band = uv.x * 0.8 + uv.y * 0.55 - 0.65 - uTilt.x * 0.85 - uTilt.y * 0.6;
  float flare = exp(-band * band * 7.0);
  float base = 0.13 + 0.62 * flare;

  // Glitter: grains that each light up at one angle.
  vec2 grain = floor(frag * 0.62);
  float pick = hash(grain);
  float own = hash(grain + 17.0);
  float turn = abs(fract(own + uTilt.x * 1.4 + uTilt.y * 1.1) - 0.5) * 2.0;
  float spark = step(0.955, pick) * smoothstep(0.86, 1.0, turn) * (0.35 + flare);

  vec3 light = color * stamp * base + vec3(1.0, 0.98, 0.94) * (spark * 0.9 + flare * 0.1);
  light *= uIntensity;

  // Keeps to the rounded card.
  vec2 e = abs(frag - uSize * 0.5) - uSize * 0.5 + uRadius;
  float outside = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - uRadius;
  light *= clamp(0.5 - outside, 0.0, 1.0);
  light = clamp(light, 0.0, 1.0);
  fragColor = vec4(light, max(light.r, max(light.g, light.b)));
}
