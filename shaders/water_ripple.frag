#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uStrength;
uniform float uSpeed;
uniform float uLength;
uniform float uGloss;
// x, y, age in seconds, force.
uniform vec4 uDrops[8];
uniform sampler2D uImage;

out vec4 fragColor;

vec4 child(vec2 p) {
  vec2 uv = clamp(p / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uImage, uv);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  // Slope of the water surface, summed over all rings.
  vec2 slope = vec2(0.0);
  for (int i = 0; i < 8; i++) {
    vec4 drop = uDrops[i];
    if (drop.w <= 0.0) continue;
    vec2 away = p - drop.xy;
    float d = max(length(away), 0.001);
    float front = drop.z * uSpeed;
    float x = (d - front) / uLength;
    // A packet of waves behind the front, spreading and dying as it travels.
    float width = 1.5 + drop.z * 1.3;
    float envelope = exp(-x * x / (width * width) * 1.6);
    float fade = drop.w * exp(-drop.z * 1.25) / (1.0 + d / (uLength * 14.0));
    fade *= smoothstep(0.0, 0.08, drop.z) * smoothstep(0.0, uLength * 0.4, d);
    slope += away / d * cos(x * 6.2831) * envelope * fade;
  }
  vec4 color = child(p - slope * uStrength);
  // Water splits light a little: red bends less than blue.
  color.r = mix(color.r, child(p - slope * uStrength * 0.86).r, 0.85);
  color.b = mix(color.b, child(p - slope * uStrength * 1.14).b, 0.85);
  float light = dot(slope, normalize(vec2(-0.5, -0.86)));
  float glint = pow(max(light, 0.0), 2.0) * 1.5 + max(light, 0.0) * 0.35;
  float shade = max(-light, 0.0) * 0.4;
  color.rgb += glint * uGloss * color.a;
  color.rgb *= 1.0 - shade * uGloss;
  fragColor = color;
}
