// LiquidDroid magnifier, ported from the loupe branch of lens.wgsl.
// Copyright LiquidDroid contributors. Apache License 2.0.
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uPixel;
uniform float uZoom;
uniform vec4 uMatrix;
uniform vec2 uOrigin;
uniform vec2 uHost;
uniform vec2 uFocus;    // offset of the magnified point from the lens center
uniform float uRadius;
uniform sampler2D uSource;

out vec4 fragColor;

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 local = px - halfSize;
  float radius = clamp(uRadius, 0.0, min(halfSize.x, halfSize.y));
  vec2 q = abs(local) - halfSize + vec2(radius);
  vec2 outward = max(q, vec2(0.0));
  float len = length(outward);
  float inside = radius - len - min(max(q.x, q.y), 0.0);
  vec2 axial = q.x >= q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
  vec2 side = vec2(local.x < 0.0 ? -1.0 : 1.0, local.y < 0.0 ? -1.0 : 1.0);
  vec2 normal = side * (len > 0.0001 ? outward / max(len, 0.0001) : axial);
  float pixel = max(abs(normal.x) + abs(normal.y), 0.0001) * uPixel;
  float alpha = clamp(0.5 + inside / pixel, 0.0, 1.0);
  // No early exit: Windows drivers can reject a sampler after a return.
  float rim = clamp(min(halfSize.x, halfSize.y) * 0.19, 0.5, 5.0);
  float t = 1.0 - clamp(inside / rim, 0.0, 1.0);
  float t2 = t * t;
  vec2 at = halfSize + uFocus + (local - normal * (t2 * rim * 0.36)) / uZoom;
  vec2 h = vec2(dot(uMatrix.xz, at), dot(uMatrix.yw, at)) + uOrigin;
  vec4 bg = texture(uSource, clamp(h, vec2(0.5), uHost - vec2(0.5)) / uHost);
  vec3 c = bg.rgb / max(bg.a, 0.0001);
  float line = 1.0 - smoothstep(0.0, 1.5 * uPixel, abs(inside - 0.5 * uPixel));
  float f = dot(normal, vec2(-0.6, -0.8));
  c *= 1.0 - t2 * 0.055 - (1.0 - f * f) * 0.22 * line;
  float glint = clamp((0.17 + 0.66 * max(f, 0.0) + 0.45 * f * f) * line + t2 * t2 * 0.08, 0.0, 1.0);
  c = clamp(mix(c, vec3(1.0), glint), vec3(0.0), vec3(1.0));
  float coverage = alpha * max(bg.a, glint);
  fragColor = vec4(c * coverage, coverage);
}
