#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec2 uCentre;
uniform float uRadius;
uniform float uTurn;
uniform float uSun;
uniform vec3 uLand;
uniform vec3 uBand;
uniform vec3 uAir;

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
  return noise(p) * 0.5 + noise(p * 2.1 + 5.3) * 0.27 + noise(p * 4.3 + 1.7) * 0.15 + noise(p * 8.9 + 9.1) * 0.08;
}

// Light and gaps of the ring at this many planet radii from the middle.
float ring(float d) {
  float span = smoothstep(1.38, 1.44, d) * smoothstep(2.32, 2.2, d);
  float grooves = 0.55 + 0.45 * noise(vec2(d * 26.0, 3.0));
  grooves *= 0.75 + 0.25 * noise(vec2(d * 90.0, 8.0));
  float gap = 1.0 - 0.92 * smoothstep(0.035, 0.018, abs(d - 1.93));
  return span * grooves * gap;
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uCentre) / uRadius;
  float px = 1.5 / uRadius;
  // The planet leans to the side, and its ring with it.
  const float lean = -0.38;
  mat2 turn = mat2(cos(lean), -sin(lean), sin(lean), cos(lean));
  p = turn * p;
  float r = length(p);
  vec3 sun = normalize(vec3(cos(uSun), -0.34, sin(uSun)));

  vec3 color = vec3(0.0);
  float cover = 0.0;

  // The ring is a flat disc seen from slightly above.
  const float tilt = 0.27;
  vec2 flat_ = vec2(p.x, p.y / tilt);
  float away = length(flat_);
  float dust = ring(away);
  // The planet throws its shadow across the ring.
  vec3 spot = vec3(flat_.x, 0.0, -flat_.y);
  float along = dot(spot, sun);
  float beside = length(spot - sun * along);
  float dark = along < 0.0 ? smoothstep(1.03, 0.94, beside) : 0.0;
  vec3 ice = mix(uBand, vec3(1.0, 0.95, 0.88), 0.45) * (0.55 + 0.45 * clamp(sun.z + 0.9, 0.0, 1.0));
  vec4 band = vec4(ice * (1.0 - 0.94 * dark), 1.0) * dust * 0.92;
  bool front = p.y > 0.0;

  if (!front) {
    color = band.rgb;
    cover = band.a;
  }

  float body = smoothstep(1.0 + px, 1.0 - px, r);
  if (body > 0.0) {
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 n = vec3(p, z);
    // Bands of cloud bent by turbulence, wrapped round the globe.
    float lon = atan(n.x, n.z) + uTurn;
    float lat = asin(clamp(n.y, -1.0, 1.0));
    vec2 q = vec2(lon * 1.6, lat * 3.2);
    float storm = cloud(q * vec2(1.0, 1.4) + 7.0);
    float stripes = 0.5 + 0.5 * sin(lat * 15.0 + storm * 4.6 + 0.6 * sin(lon * 2.0));
    float fine = cloud(vec2(lon * 2.4 + storm * 1.6, lat * 17.0));
    vec3 ground = mix(uLand, uBand, stripes * 0.75 + fine * 0.35 - 0.1);
    ground = mix(ground, vec3(1.0, 0.96, 0.9), smoothstep(0.62, 0.86, fine) * 0.3);
    float day = dot(n, sun);
    float lit = smoothstep(-0.14, 0.75, day);
    // The ring shades the planet in turn.
    float reach = -n.y / sun.y;
    vec3 hit = n + sun * reach;
    float veil = reach > 0.0 ? ring(length(hit.xz)) * 0.62 : 0.0;
    vec3 c = ground * lit * lit * 1.12 * (1.0 - veil);
    // Sunset where day meets night, and air along the rim.
    c += uAir * 0.4 * smoothstep(-0.22, 0.08, day) * smoothstep(0.34, 0.02, day);
    float rim = pow(1.0 - z, 2.6);
    c += uAir * rim * 1.15 * smoothstep(-0.3, 0.5, day);
    c += ground * 0.012;
    color = mix(color, c, body);
    cover = mix(cover, 1.0, body);
  }

  // Air glows past the edge on the lit side.
  float outside = max(r - 1.0, 0.0);
  float side = dot(p / max(r, 0.001), sun.xy);
  float halo = exp(-outside * 15.0) * smoothstep(-0.35, 0.8, side) * (1.0 - body);
  color += uAir * halo * 0.75;
  cover = max(cover, halo * 0.6);

  if (front) {
    color = color * (1.0 - band.a) + band.rgb;
    cover = cover * (1.0 - band.a) + band.a;
  }
  color = clamp(color, 0.0, 1.0);
  fragColor = vec4(color, max(cover, max(color.r, max(color.g, color.b))));
}
