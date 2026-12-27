// Free-moving drops of thick glass that merge through surface tension.
// New for superfluidflutter. Apache License 2.0.
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // pane, logical pixels
uniform float uPixel;   // logical size of one device pixel
uniform float uTension; // reach of the necks between drops
uniform vec4 uMatrix;   // pane to host, linear part (a, b, c, d)
uniform vec2 uOrigin;   // pane origin in host
uniform vec2 uHost;     // host size
uniform float uRefraction;
uniform float uDark;
uniform vec4 uGlow;     // rgb, amount
uniform vec4 uDrops[8]; // x, y, radius, unused
uniform sampler2D uSource;

out vec4 fragColor;

vec4 source(vec2 p) {
  vec2 h = vec2(dot(uMatrix.xz, p), dot(uMatrix.yw, p)) + uOrigin;
  return texture(uSource, clamp(h, vec2(0.5), uHost - vec2(0.5)) / uHost);
}

float bump(float x) {
  return exp(-x * x);
}

void main() {
  vec2 px = FlutterFragCoord().xy;

  // An exponential smooth minimum does not depend on the order of the drops,
  // so nothing jumps while they swap places.
  float nearest = 100000.0;
  for (int i = 0; i < 8; i++) {
    if (uDrops[i].z > 0.5) {
      nearest = min(nearest, length(px - uDrops[i].xy) - uDrops[i].z);
    }
  }
  float sum = 0.0;
  float radius = 0.0;
  vec2 slope = vec2(0.0);
  for (int i = 0; i < 8; i++) {
    if (uDrops[i].z > 0.5) {
      vec2 delta = px - uDrops[i].xy;
      float reach = length(delta);
      float weight = exp(-(reach - uDrops[i].z - nearest) / uTension);
      sum += weight;
      radius += weight * uDrops[i].z;
      slope += weight * delta / max(reach, 0.001);
    }
  }
  sum = max(sum, 0.0001);
  slope /= sum;
  radius = max(radius / sum, 1.0);
  float steep = length(slope);
  vec2 normal = slope / max(steep, 0.001);
  float inside = (uTension * log(sum) - nearest) / max(steep, 0.4);
  float alpha = clamp(0.5 + inside / uPixel, 0.0, 1.0);

  // The body is a dome: a calm magnifier in the middle, and a rim that
  // bends light so far that it shows the scene upside down.
  float rho = 1.0 - clamp(inside / radius, 0.0, 1.0);
  float r2 = rho * rho;
  float r4 = r2 * r2;
  float r8 = r4 * r4;
  float bend = radius * (0.20 * rho + 1.12 * r8 * rho) * uRefraction;
  float split = 0.010 + 0.042 * r4;
  vec4 middle = source(px - slope * bend);
  vec3 c = vec3(
    source(px - slope * bend * (1.0 - split)).r,
    middle.g,
    source(px - slope * bend * (1.0 + split)).b
  );

  vec2 key = vec2(-0.48, -0.877);
  float facing = dot(normal, key);
  float lit = max(facing, 0.0);
  float back = max(-facing, 0.0);
  float line = clamp(1.0 - abs(inside - 0.9) / 1.3, 0.0, 1.0);

  // Absorption darkens the shoulder on light scenes and lifts dark ones.
  c = mix(c * (1.0 - 0.10 * r4), c * 1.05 + vec3(0.030 + 0.035 * r4), uDark);
  vec3 film = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + 1.5 * rho + 0.30 * normal.x + 0.22 * normal.y));
  c += film * r8 * 0.17 * steep;
  c += uGlow.rgb * uGlow.a * (0.10 * r4 + 0.55 * back * back * back * bump((rho - 0.93) / 0.07));
  c += vec3(0.62 * lit * lit * lit * bump((rho - 0.915) / 0.040));
  c += vec3(0.75 * pow(lit, 26.0) * bump((rho - 0.70) / 0.060));
  c += vec3(line * (0.16 + 0.60 * lit * lit + 0.34 * back * back));

  // Outside, the drop shades the scene and leaks a little color into it.
  float gap = max(-inside, 0.0);
  float shade = 0.50 * exp(-gap / 15.0) * (1.0 - alpha);
  vec3 leak = uGlow.rgb * uGlow.a * 0.13 * exp(-gap / 30.0) * (1.0 - alpha);
  fragColor = vec4(clamp(c, vec3(0.0), vec3(1.0)) * alpha + leak, clamp(alpha + shade, 0.0, 1.0));
}
