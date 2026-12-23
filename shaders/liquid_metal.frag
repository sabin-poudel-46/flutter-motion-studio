#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uPixel;
uniform vec3 uTint;
uniform vec3 uSky;
uniform vec3 uFloor;
// x, y, radius.
uniform vec4 uBlobs[8];

out vec4 fragColor;

// A photographer's studio: a bright ceiling, two soft boxes, a dark horizon
// and light bouncing back off the floor.
vec3 studio(vec3 d) {
  float up = -d.y;
  vec3 c = mix(uFloor * 0.92, uSky * 0.16, smoothstep(-0.55, 0.0, up));
  c = mix(c, uSky * 0.75, smoothstep(0.02, 0.2, up));
  c = mix(c, uSky * 1.08, smoothstep(0.3, 0.95, up));
  float left = smoothstep(0.12, 0.0, abs(d.x + 0.52) - 0.17)
             * smoothstep(0.1, 0.0, abs(d.y + 0.36) - 0.3);
  float right = smoothstep(0.08, 0.0, abs(d.x - 0.72) - 0.05)
              * smoothstep(0.12, 0.0, abs(d.y + 0.1) - 0.5);
  c = mix(c, vec3(1.25), left * 0.95 + right * 0.8);
  return c;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float field = 0.0;
  vec2 slope = vec2(0.0);
  float radius = 0.0;
  float shadow = 0.0;
  for (int i = 0; i < 8; i++) {
    vec4 b = uBlobs[i];
    if (b.z <= 0.0) continue;
    vec2 v = p - b.xy;
    float d2 = max(dot(v, v), 0.01);
    float w = b.z * b.z / d2;
    field += w;
    slope -= 2.0 * v * w / d2;
    radius += w * b.z;
    vec2 s = (p - b.xy - vec2(0.0, b.z * 0.95)) / vec2(b.z * 1.5, b.z * 1.15);
    shadow += exp(-dot(s, s) * 2.2);
  }
  radius /= field;

  vec2 uv = p / uSize;
  vec3 back = mix(uSky, uFloor, smoothstep(0.0, 1.0, uv.y));
  back *= 1.0 - 0.3 * clamp(shadow, 0.0, 1.0);

  // For one ball this is exactly a sphere: 1/field is distance squared over
  // radius squared. Where balls meet it blends into a smooth neck.
  float inside = 1.0 - 1.0 / field;
  float edge = clamp(inside * radius / (2.0 * uPixel) + 0.5, 0.0, 1.0);
  vec3 n = vec3(-slope / (field * field) * radius * 0.5,
                sqrt(max(inside, 0.0)));
  n = normalize(n + vec3(0.0, 0.0, 0.0001));
  vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
  vec3 metal = studio(r) * mix(vec3(1.0), uTint, 0.75);
  float rim = pow(1.0 - n.z, 3.0);
  metal = mix(metal, back * 0.9, rim * 0.5);
  fragColor = vec4(mix(back, metal, edge), 1.0);
}
