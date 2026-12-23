#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uSpread;
uniform float uSwirl;
uniform vec3 uWater;
// x, y, age in seconds, seed.
uniform vec4 uDrops[7];
uniform vec4 uInks[7];

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 345.45));
  p += dot(p, p + 34.345);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = mat2(1.6, 1.2, -1.2, 1.6) * p;
    a *= 0.5;
  }
  return v;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float unit = min(uSize.x, uSize.y);
  vec2 p = frag / unit;
  // Light that is left after passing through every ink.
  vec3 light = uWater * (1.0 - 0.06 * length(frag / uSize - vec2(0.5, 0.4)));
  for (int i = 0; i < 7; i++) {
    vec4 drop = uDrops[i];
    if (uInks[i].w <= 0.0) continue;
    float age = drop.z;
    float grow = 1.0 - exp(-age * 0.62);
    vec2 q = p - drop.xy / unit;
    // Ink is heavier than water, so the cloud sinks as it opens.
    q.y -= 0.07 * grow;
    float reach = uSpread * (0.1 + 0.9 * grow);
    float far = length(q) / reach;
    if (far > 1.5) continue;
    // The cloud is bent by noise, and that noise is bent by noise again. The
    // second fold is what turns lumps into curling sheets.
    // Turned differently for each drop, so the noise shows no grain.
    float cs = cos(drop.w), sn = sin(drop.w);
    vec2 s = mat2(cs, sn, -sn, cs) * q * 4.2 + drop.w * 3.7;
    float slow = uTime * 0.05;
    vec2 a = vec2(cloud(s + slow), cloud(s + vec2(5.2, 1.3) - slow)) - 0.47;
    vec2 b = vec2(cloud(s + 3.6 * uSwirl * grow * a + vec2(1.7, 9.2)),
                  cloud(s + 3.6 * uSwirl * grow * a + vec2(8.3, 2.8) + slow)) - 0.47;
    float d = length(q + b * uSwirl * reach * 1.5) / reach;
    float body = smoothstep(1.0, 0.12, d);
    // Thin where a sheet is seen flat, dense where it is seen edge on.
    float fold = 1.0 - abs(2.0 * cloud(s * 1.2 + 4.6 * b + 2.0) - 0.95);
    fold = mix(1.0, 0.18 + 1.5 * fold * fold * fold, grow);
    float density = body * fold * mix(3.4, 1.15, grow);
    density *= 0.55 + 0.45 * exp(-age * 0.25);
    density *= smoothstep(0.0, 0.1, age) * uInks[i].w;
    light *= exp(-density * (1.02 - uInks[i].rgb) * 1.9);
  }
  // A grain finer than the eye resolves hides banding in the pale parts.
  light += (hash(frag) - 0.5) / 200.0;
  fragColor = vec4(clamp(light, 0.0, 1.0), 1.0);
}
