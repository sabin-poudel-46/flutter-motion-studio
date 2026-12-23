#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;
uniform float uHorizon;
uniform float uActivity;
uniform vec3 uSkyTop;
uniform vec3 uSkyLow;
uniform vec3 uLow;
uniform vec3 uHigh;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 345.45));
  p += dot(p, p + 34.345);
  return fract(p.x * p.y);
}

float line(float x) {
  float i = floor(x);
  float f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(hash(vec2(i, 7.3)), hash(vec2(i + 1.0, 7.3)), f);
}

// One curtain hangs from a drifting, folded rail.
vec2 curtain(vec2 p, float n) {
  float t = uTime * (0.05 + 0.014 * n) * uActivity;
  float x = p.x * (1.1 + 0.22 * n) + n * 3.71;
  float fold = sin(x * 1.7 + t * 2.1) * 0.5 + sin(x * 3.1 - t * 1.6 + n) * 0.27
             + sin(x * 6.7 + t * 2.7) * 0.08;
  float rail = 0.7 - 0.13 * n + fold * 0.24;
  float above = rail - p.y;
  // Sharp along the hem, fading for a long way up.
  float body = smoothstep(-0.025, 0.018, above) * exp(-max(above, 0.0) * (5.6 - 0.4 * n));
  // Rays follow the folds, so they crowd where the curtain turns.
  float along = x * 5.0 + fold * 4.2;
  float rays = line(along * 3.1 + t * 3.0) * 0.55 + line(along * 9.0 - t * 5.0) * 0.45;
  rays = mix(0.35, 1.35, rays * rays);
  float shimmer = 0.62 + 0.55 * line(x * 1.3 - t * 4.0 + n * 9.0);
  return vec2(body * rays * shimmer, max(above, 0.0));
}

vec3 sky(vec2 p, float aspect) {
  vec3 c = mix(uSkyTop, uSkyLow, smoothstep(0.0, 1.0, p.y / max(uHorizon, 0.01)));
  vec2 grid = vec2(p.x * aspect, p.y) * 62.0;
  vec2 cell = floor(grid);
  float pick = hash(cell);
  if (pick > 0.9) {
    vec2 at = vec2(hash(cell + 3.1), hash(cell + 8.7)) * 0.7 + 0.15;
    float d = length(fract(grid) - at);
    float twinkle = 0.75 + 0.25 * sin(uTime * (0.8 + 2.0 * pick) + pick * 90.0);
    float bright = (pick - 0.9) * 10.0;
    c += vec3(0.85, 0.92, 1.0) * smoothstep(0.11, 0.02, d) * bright * bright * twinkle * 0.9;
  }
  vec2 q = vec2(p.x * aspect, p.y / max(uHorizon, 0.01));
  for (int i = 0; i < 4; i++) {
    float n = float(i);
    vec2 a = curtain(q, n);
    vec3 tint = mix(uLow, uHigh, smoothstep(0.08, 0.42, a.y));
    c += tint * a.x * uIntensity * (0.68 - 0.1 * n);
  }
  return c;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = frag / uSize;
  float aspect = uSize.x / uSize.y * 1.15;
  vec3 c;
  if (p.y <= uHorizon) {
    c = sky(p, aspect);
  } else {
    // Still water: the sky again, squeezed, darker and shivering a little.
    float depth = (p.y - uHorizon) / max(1.0 - uHorizon, 0.001);
    float shiver = sin(depth * 70.0 / (0.25 + depth) + uTime * 1.6) * 0.004
                 + sin(p.x * 34.0 + depth * 40.0 + uTime * 1.1) * 0.0025;
    vec2 m = vec2(p.x + shiver * (0.5 + depth), uHorizon - depth * uHorizon * 0.9 + shiver * 2.0);
    c = sky(m, aspect) * mix(0.72, 0.34, depth);
  }
  c += (hash(frag) - 0.5) / 180.0;
  fragColor = vec4(c / (1.0 + 0.22 * max(max(c.r, c.g), c.b)), 1.0);
}
