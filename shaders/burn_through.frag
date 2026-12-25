#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec2 uFrom;
uniform float uProgress;
uniform float uTime;
uniform float uReach;
uniform vec3 uEmber;
uniform sampler2D uImage;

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
  return noise(p) * 0.55 + noise(p * 2.3 + 7.1) * 0.28 + noise(p * 5.1 + 3.7) * 0.17;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = clamp(p / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif

  // Paper burns outwards from one point, faster where it is thin. Everything
  // below is measured in the distance still to go before the flame arrives.
  float unit = min(uSize.x, uSize.y);
  float thin = cloud(p / unit * 5.0);
  float fine = noise(p / unit * 34.0);
  float d = distance(p, uFrom) / uReach;
  float left = d + (thin - 0.5) * 0.52 + fine * 0.035 + 0.2 - uProgress * 1.52;

  // One way out of main: several break the build on Windows.
  if (left <= 0.0) {
    // Burnt away. The new scene is still lit by the fire next to it.
    float near = exp(left * 26.0) * (1.0 - smoothstep(0.9, 1.0, uProgress));
    vec3 glow = uEmber * near * 0.55;
    fragColor = vec4(glow, max(glow.r, max(glow.g, glow.b)));
  } else {
    // Heat makes the paper curl and shiver just ahead of the edge.
    float heat = exp(-left * 13.0);
    vec2 shift = vec2(noise(p / unit * 9.0 + uTime * 1.7) - 0.5,
                      noise(p / unit * 9.0 - uTime * 1.4 + 9.0) - 0.5) * heat * 0.03;
    vec4 paper = texture(uImage, clamp(uv + shift, vec2(0.001), vec2(0.999)));

    // Yellows, browns, then chars.
    float scorch = exp(-left * 9.0);
    float chars = smoothstep(0.075, 0.018, left + (fine - 0.5) * 0.02);
    vec3 c = paper.rgb;
    float grey = dot(c, vec3(0.3, 0.59, 0.11));
    c = mix(c, grey * vec3(0.72, 0.45, 0.22), min(1.0, scorch * 0.95));
    c = mix(c, vec3(0.045, 0.03, 0.028), chars);

    // A thin line of fire, brighter where air gets in.
    float breath = 0.65 + 0.7 * noise(p / unit * 14.0 + vec2(uTime * 1.3, -uTime * 2.1));
    float line = smoothstep(0.022, 0.0, left) * breath;
    float crawl = smoothstep(0.6, 0.95, noise(p / unit * 46.0 + uTime * 0.6)) * chars * 0.7;
    vec3 fire = uEmber * (line * 1.5 + crawl) + vec3(1.0, 0.86, 0.55) * pow(line, 3.0);
    c += fire;

    // Nothing is scorched before the match is lit.
    float lit = smoothstep(0.0, 0.06, uProgress);
    fragColor = vec4(mix(paper.rgb, clamp(c, 0.0, 1.0) * paper.a, lit), paper.a);
  }
}
