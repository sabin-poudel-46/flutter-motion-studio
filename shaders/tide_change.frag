#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uProgress;
uniform float uTime;
uniform float uSwell;
uniform vec3 uWater;
uniform vec3 uFoam;
uniform sampler2D uImage;

out vec4 fragColor;

vec4 child(vec2 uv) {
  uv = clamp(uv, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uImage, uv);
}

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

// Height of the surface over x, for one of two waves behind each other.
float surface(float x, float layer) {
  float t = uTime;
  float w = sin(x * 5.2 + t * 2.6 + layer * 1.9) * 0.5
          + sin(x * 9.1 - t * 3.3 + layer * 4.1) * 0.24
          + sin(x * 17.0 + t * 4.7 + layer) * 0.09;
  return w * uSwell;
}

// Bright net that light makes on the ground under moving water.
float caustic(vec2 p) {
  float t = uTime * 0.9;
  float v = 1.0;
  for (int i = 0; i < 3; i++) {
    float k = float(i) + 1.0;
    p += vec2(sin(p.y * 1.7 + t * k * 0.6), cos(p.x * 1.6 - t * 0.7)) * 0.62;
    v = min(v, abs(sin(p.x + k) * cos(p.y - k * 0.7)));
  }
  return pow(1.0 - v, 9.0);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float unit = min(uSize.x, uSize.y);
  vec2 p = frag / unit;
  vec2 uv = frag / uSize;
  float tall = uSize.y / unit;

  // The water comes up from below and leans into its rise.
  float rise = uProgress * (tall + 0.42) - 0.21;
  float lean = 0.16 * sin(uProgress * 3.14159) * (p.x / (uSize.x / unit) - 0.5);
  float level = tall - rise + lean;
  float back = p.y - (level - 0.035 + surface(p.x + 0.4, 1.0) * 0.085);
  float depth = p.y - (level + surface(p.x, 0.0) * 0.095);
  float px = 1.2 / unit;

  float behind = smoothstep(-px, px, back);
  float inside = smoothstep(-px, px, depth);
  // One way out of main: several break the build on Windows.
  if (behind <= 0.0 && inside <= 0.0) {
    fragColor = vec4(0.0);
  } else {
    // Seen through the water everything sways, most near the surface. It clears
    // as the water settles.
    float calm = 1.0 - smoothstep(0.62, 1.0, uProgress);
    float d = max(depth, 0.0);
    float sway = calm * (0.35 + exp(-d * 3.0));
    vec2 shift = vec2(sin(p.y * 15.0 + uTime * 3.1) + 0.6 * sin(p.y * 31.0 - uTime * 4.3),
                      cos(p.x * 13.0 + uTime * 2.7)) * 0.011 * sway;
    // The surface is a lens: it magnifies a narrow strip below it.
    shift.y -= 0.075 * exp(-d * 17.0) * calm;
    vec3 c = child(uv + shift * unit / uSize).rgb;
    float thick = calm * (0.62 * (1.0 - exp(-d * 2.4)) + 0.16);
    c = mix(c, uWater, clamp(thick, 0.0, 0.9));
    c += uFoam * caustic(p * 7.5) * calm * 0.34 * exp(-d * 1.1);

    // Bubbles are carried up with it.
    for (int i = 0; i < 2; i++) {
      float s = 7.0 + float(i) * 6.0;
      vec2 q = vec2(p.x * s, p.y * s + uTime * (1.7 + float(i)));
      vec2 cell = floor(q);
      float own = hash(cell + float(i) * 31.0);
      vec2 o = fract(q) - 0.5 - vec2(0.28 * sin(uTime * 2.0 + own * 40.0), 0.2 * (own - 0.5));
      float r = 0.05 + 0.13 * fract(own * 7.0);
      float b = length(o);
      float ring_ = smoothstep(0.05, 0.0, abs(b - r)) * 0.55 + smoothstep(r * 0.5, 0.0, length(o + r * 0.38)) * 0.8;
      c += uFoam * ring_ * step(0.7, own) * calm * smoothstep(0.02, 0.14, depth);
    }

    // Foam and a bright meniscus along the edge.
    float froth = noise(vec2(p.x * 26.0 + uTime * 1.2, p.y * 26.0)) * 0.6 + noise(p * 61.0) * 0.4;
    float line = smoothstep(0.011, 0.003, depth);
    float spill = smoothstep(0.05, 0.0, depth) * smoothstep(0.42, 0.66, froth);
    c = mix(c, uFoam, clamp(line + spill * 0.8, 0.0, 1.0));

    // The wave behind is only a strip of darker water.
    vec3 rear = mix(uWater, uFoam, 0.2 + 0.35 * smoothstep(0.012, 0.0, back));
    vec3 color = mix(rear, c, inside);
    float cover = max(inside, behind * 0.86);
    fragColor = vec4(clamp(color, 0.0, 1.0) * cover, cover);
  }
}
