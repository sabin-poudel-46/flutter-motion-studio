#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uSource;
uniform float uIntensity;
uniform float uBeams;
uniform float uLength;
uniform vec3 uColor;

out vec4 fragColor;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float line(float x) {
  float i = floor(x);
  float f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(hash(i), hash(i + 1.0), f);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float unit = min(uSize.x, uSize.y);
  vec2 v = (frag - uSource * uSize) / unit;
  float d = length(v);
  float a = atan(v.x, v.y);
  // Leaves shift overhead: two rows of gaps sliding past each other.
  float gaps = line(a * uBeams + uTime * 0.16 + 40.0)
             * line(a * uBeams * 1.7 - uTime * 0.11 + 90.0);
  float fine = line(a * uBeams * 5.0 + uTime * 0.23 + 10.0);
  float beam = smoothstep(0.16, 0.62, gaps) * (0.75 + 0.4 * fine);
  // Light thins with distance and drifts through uneven air.
  float reach = exp(-d * d / (uLength * uLength));
  float air = 0.8 + 0.2 * sin(d * 7.0 - uTime * 0.35 + a * 4.0);
  float glow = exp(-d * 3.4) * 0.8;
  float light = (beam * reach * air * 0.62 + glow) * uIntensity;
  light += (hash(dot(frag, vec2(0.0127, 0.0719))) - 0.5) / 140.0 * step(0.004, light);
  // Coverage follows brightness, so darkness leaves the picture untouched.
  vec3 c = uColor * max(light, 0.0);
  c = min(c, vec3(1.0));
  fragColor = vec4(c, max(c.r, max(c.g, c.b)));
}
