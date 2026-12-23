#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uPower;
uniform float uCurve;
uniform float uLines;
uniform float uPitch;
uniform float uFringe;
uniform float uGlow;
uniform sampler2D uImage;

out vec4 fragColor;

vec3 child(vec2 uv) {
  uv = clamp(uv, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uImage, uv).rgb;
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 345.45));
  p += dot(p, p + 34.345);
  return fract(p.x * p.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 v = frag / uSize * 2.0 - 1.0;

  // The front of the tube bulges.
  vec2 bend = v + v * (v.yx * v.yx) * uCurve * 0.16;
  bend *= 1.0 + uCurve * 0.012;

  // Outside the picture: a dark bezel with rounded inner corners.
  vec2 e = abs(bend) - 1.0 + 0.09;
  float edge = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.09;
  float inside = smoothstep(0.004, -0.012, edge);

  // Switching: the beam collapses to a line, then to a dot, and brightens on
  // the way because the same light falls on less glass.
  float tall = clamp((uPower - 0.32) / 0.68, 0.0, 1.0);
  tall = tall * tall * (3.0 - 2.0 * tall);
  float wide = clamp(uPower / 0.38, 0.0, 1.0);
  wide = 1.0 - pow(1.0 - wide, 3.0);
  vec2 open = vec2(max(wide, 0.004), max(tall, 0.0045));
  vec2 q = bend / open;
  float lit = smoothstep(1.02, 0.98, abs(q.x)) * smoothstep(1.02, 0.98, abs(q.y));
  vec2 uv = q * 0.5 + 0.5;

  // Red, green and blue miss each other more towards the corners.
  vec2 miss = v * dot(v, v) * uFringe * 0.0034;
  vec3 c = vec3(child(uv + miss).r, child(uv).g, child(uv - miss).b);
  // Bright parts bleed sideways in the phosphor.
  vec3 near = vec3(0.0);
  for (int i = 1; i <= 4; i++) {
    float o = float(i) * 0.0052;
    near += child(uv + vec2(o, 0.0)) + child(uv - vec2(o, 0.0));
  }
  near /= 8.0;
  c = c * 0.86 + near * near * uGlow * 0.75;

  // Scan lines swell where the picture is bright.
  float row = 0.5 + 0.5 * cos(frag.y / uPitch * 6.28318);
  float bright = dot(c, vec3(0.3, 0.59, 0.11));
  float line = pow(row, mix(1.7, 0.65, bright));
  c *= mix(1.0, 0.32 + 1.0 * line, uLines);
  // Stripes of coloured phosphor.
  float third = mod(floor(frag.x * 1.2), 3.0);
  vec3 mask = vec3(third < 0.5 ? 1.0 : 0.72, third > 0.5 && third < 1.5 ? 1.0 : 0.72,
                   third > 1.5 ? 1.0 : 0.72);
  c *= mix(vec3(1.0), mask * 1.2, uLines * 0.65);

  // A slow, faint bar rolls down, and the signal is never quite clean.
  float roll = fract(v.y * 0.5 + 0.5 - uTime * 0.09);
  c *= 1.0 + 0.07 * smoothstep(0.0, 0.5, roll) * smoothstep(1.0, 0.5, roll) - 0.03;
  c += (hash(floor(frag) + floor(uTime * 24.0) * 7.13) - 0.5) * 0.045;

  float shrink = 1.0 - min(open.x, 1.0) * min(open.y, 1.0);
  c = mix(c, vec3(0.92, 0.98, 1.0), smoothstep(0.75, 1.0, shrink) * 0.92);
  c *= lit * smoothstep(0.0, 0.14, uPower);
  // Glow round a collapsing beam.
  float halo = exp(-dot(bend * vec2(1.0, 5.0) / max(open.x, 0.12), bend * vec2(1.0, 5.0) / max(open.x, 0.12)));
  c += vec3(0.5, 0.7, 0.85) * halo * smoothstep(0.55, 1.0, shrink) * smoothstep(0.0, 0.25, uPower) * 0.55;

  // Darker corners, and the room mirrored softly in the glass.
  c *= 1.0 - 0.38 * smoothstep(0.35, 1.5, length(v));
  float room = smoothstep(0.55, 0.0, length((v - vec2(-0.5, -0.72)) * vec2(0.9, 2.1)));
  c += vec3(0.7, 0.8, 0.9) * room * 0.055 * uCurve;

  vec3 bezel = vec3(0.055, 0.052, 0.06) + 0.05 * smoothstep(0.05, 0.0, edge) * (0.5 + 0.5 * v.y);
  fragColor = vec4(mix(bezel, clamp(c, 0.0, 1.0), inside), 1.0);
}
