#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec2 uLook;
uniform float uDepth;
uniform float uPower;
uniform vec3 uNear;
uniform vec3 uFar;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 345.45));
  p += dot(p, p + 34.345);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 turn = mat2(0.8, 0.6, -0.6, 0.8);
  for (int i = 0; i < 5; i++) {
    v += a * noise(p);
    p = turn * p * 2.03 + 11.7;
    a *= 0.5;
  }
  return v;
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uSize * 0.5) / min(uSize.x, uSize.y);
  // Flying forward spreads the clouds; looking round shifts them.
  vec2 q = p * (1.9 - 0.75 * uDepth) + uLook * 0.32 + vec2(3.1, 1.7);
  vec2 warp = vec2(cloud(q * 1.3 + 4.0), cloud(q * 1.3 + 19.0)) - 0.5;
  float gas = cloud(q * 1.6 + warp * 1.9);
  float dust = cloud(q * 2.6 - warp * 1.5 + 31.0);
  // The clouds lie along a slanted band.
  float band = exp(-pow(dot(p + uLook * 0.2, vec2(0.5, 0.87)) + 0.1 * warp.x, 2.0) * 5.0);
  float light = smoothstep(0.38, 0.86, gas) * (0.25 + 0.95 * band);
  float shade = smoothstep(0.44, 0.68, dust);
  vec3 c = mix(uFar, uNear, smoothstep(0.42, 0.72, gas + 0.12 * warp.y)) * light;
  c = c * 0.62 + uNear * pow(light, 3.0) * 0.3 + vec3(1.0, 0.85, 0.75) * pow(light, 6.0) * 0.22;
  c *= 1.0 - 0.72 * shade;
  c = c * uPower + vec3(0.012, 0.014, 0.034) + uFar * 0.035;
  // A grain too fine to see hides the steps in slow gradients.
  c += (hash(FlutterFragCoord().xy) - 0.5) / 255.0;
  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
