#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uDot;
uniform float uAmount;
uniform vec3 uPaper;
uniform vec4 uLens;
uniform float uSlip;
uniform sampler2D uImage;

out vec4 fragColor;

vec3 child(vec2 p) {
  vec2 uv = clamp(p / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uImage, uv).rgb;
}

vec4 inks(vec3 c) {
  float k = 1.0 - max(c.r, max(c.g, c.b));
  vec3 rest = (1.0 - c - k) / max(1.0 - k, 0.001);
  return vec4(rest, k * k * 0.95);
}

// Cover of one ink: dots on a screen turned by the angle with this sine and
// cosine, each as large as the picture under its middle asks for.
float screen(vec2 p, vec2 turn, int ink, float size, vec2 slip) {
  mat2 there = mat2(turn.x, turn.y, -turn.y, turn.x);
  mat2 back = mat2(turn.x, -turn.y, turn.y, turn.x);
  vec2 q = there * (p - slip) / size;
  float cover = 0.0;
  // Large dots reach into the cells next door.
  vec2 cell = floor(q);
  vec2 f = fract(q);
  vec2 step2 = vec2(f.x < 0.5 ? -1.0 : 1.0, f.y < 0.5 ? -1.0 : 1.0);
  for (int j = 0; j < 2; j++) {
    for (int i = 0; i < 2; i++) {
      vec2 at = cell + vec2(float(i), float(j)) * step2 + 0.5;
      vec4 v = inks(child(back * at * size + slip));
      float amount = ink == 0 ? v.x : ink == 1 ? v.y : ink == 2 ? v.z : v.w;
      float r = sqrt(clamp(amount, 0.0, 1.0)) * 0.74;
      float d = length(q - at);
      float soft = 0.75 / size;
      cover = max(cover, smoothstep(r + soft, r - soft, d) * step(0.02, amount));
    }
  }
  return cover;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec3 photo = child(p);

  // Under the glass the print dissolves back into the photo.
  float lens = distance(p, uLens.xy) - uLens.z;
  float in_lens = smoothstep(1.0, -1.0, lens) * uLens.w;
  float amount = uAmount * (1.0 - in_lens);

  float size = max(uDot * mix(0.35, 1.0, uAmount), 2.0);
  vec2 slip = vec2(uSlip, -uSlip * 0.6);
  float c = screen(p, vec2(0.9659, 0.2588), 0, size, slip);
  float m = screen(p, vec2(0.2588, 0.9659), 1, size, -slip);
  float y = screen(p, vec2(1.0, 0.0), 2, size, vec2(0.0));
  float k = screen(p, vec2(0.7071, 0.7071), 3, size, vec2(0.0));

  // Printing inks are not pure, which is what makes print look like print.
  vec3 print = uPaper;
  print *= mix(vec3(1.0), vec3(0.08, 0.63, 0.86), c * 0.92);
  print *= mix(vec3(1.0), vec3(0.89, 0.13, 0.46), m * 0.92);
  print *= mix(vec3(1.0), vec3(1.0, 0.87, 0.1), y * 0.95);
  print *= mix(vec3(1.0), vec3(0.11, 0.1, 0.13), k);

  vec3 color = mix(photo, print, amount);
  // Rim and soft shadow of the glass.
  float rim = smoothstep(2.6, 0.6, abs(lens + 1.0)) * uLens.w;
  float shadow = smoothstep(16.0, 0.0, lens) * step(0.0, lens) * uLens.w;
  color *= 1.0 - shadow * 0.3;
  color = mix(color, vec3(1.0), rim * 0.95);
  fragColor = vec4(color, 1.0);
}
