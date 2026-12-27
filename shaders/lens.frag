// LiquidDroid control lens, ported from `transmission` in lens.wgsl.
// Copyright LiquidDroid contributors. Apache License 2.0.
// The thumb of a switch, slider, segment or dock refracts the rail below it.
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec4 uRect;     // lens bounds in canvas coordinates
uniform vec4 uBounds;   // area covered by the source image
uniform float uPixel;
uniform float uLift;    // 0 resting, 1 raised
uniform float uReach;   // outward sample range
uniform float uDark;
uniform float uSmall;   // 1 for switch and slider thumbs
uniform float uZoom;    // magnification of the center
uniform sampler2D uSource;

out vec4 fragColor;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float tail(float value) {
  float d = clamp(value, -2.0, 2.0);
  float d2 = d * d;
  return clamp(0.5 - d * (0.560546 - d2 * (0.168213 - d2 * (0.0344543 - 0.00295448 * d2))), 0.0, 1.0);
}

float rolloff(float distance, float height) {
  float v = 1.0 - clamp(distance / max(0.0001, height), 0.0, 1.0);
  return v * v / (1.0 + sqrt(max(0.0, 1.0 - v * v)));
}

float edgeGloss(float depth, float vertical, float pixel) {
  if (depth >= 8.0) return 0.0;
  float fall = clamp(0.5 + (1.0 - depth) / pixel, 0.0, 1.0);
  float direct = depth < 1.0 ? fall * (1.0 - 0.75 * max(0.0, depth)) : 0.0;
  float key = direct * clamp((vertical - 0.173648) / 0.826352, 0.0, 1.0);
  float diffuse = clamp((vertical - 0.615661) / 0.384339, 0.0, 1.0) * clamp(1.0 - depth * 0.125, 0.0, 1.0);
  return min(1.0, key + diffuse / (1.0 + 11.333333 * (1.0 - diffuse)));
}

float box(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + vec2(r);
  return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 halfSize = uRect.zw * 0.5;
  vec2 local = px - uRect.xy - halfSize;
  float radius = min(halfSize.x, halfSize.y);
  vec2 q = abs(local) - halfSize + vec2(radius);
  vec2 outward = max(q, vec2(0.0));
  float len = length(outward);
  float distance = radius - len - min(max(q.x, q.y), 0.0);
  vec2 axial = q.x >= q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
  vec2 side = vec2(local.x < 0.0 ? -1.0 : 1.0, local.y < 0.0 ? -1.0 : 1.0);
  vec2 normal = side * (len > 0.0001 ? outward / max(len, 0.0001) : axial);
  float pixel = max(abs(normal.x) + abs(normal.y), 0.0001) * uPixel;

  float amount = uLift;
  float strength = clamp(amount, 0.0, 1.0);
  float mask = clamp(0.5 + distance / pixel, 0.0, 1.0);
  // Two soft edges four points apart form the lower return.
  float offset = box(local - vec2(0.0, 8.0), halfSize, radius);
  float ringAlpha = mix(0.1, mix(0.15, 0.40, uDark), uSmall);
  float ring = max(0.0, tail(offset * 0.23570226) - tail((offset + 4.0) * 0.23570226)) * strength * ringAlpha;
  float depth = distance + 0.66666667;
  float strip = clamp(0.5 + depth / pixel, 0.0, 1.0) * clamp(0.5 + (1.0 - depth) / pixel, 0.0, 1.0);
  float key = strip * (depth >= 1.0 ? 0.0 : 1.0 - 0.75 * max(0.0, depth)) * strength
      * max(0.66666667, (abs(normal.x) + 0.5) * 0.66666667);
  float outside = ring + (1.0 - ring) * 0.34 * key;
  // No early exit: Windows drivers can reject a sampler after a return.

  float height = 2.0 * halfSize.y * amount;
  float inner = rolloff(distance, height * mix(0.10, 0.18, uSmall)) * height * mix(0.15, 0.30, uSmall);
  float reach = uReach * rolloff(distance + inner, 36.0);
  vec2 at = px - local * (1.0 - 1.0 / uZoom) + normal * (reach - inner);
  vec2 uv = clamp((at - uBounds.xy) / uBounds.zw, vec2(0.0), vec2(1.0));
  vec4 bg = texture(uSource, uv);
  vec3 c = bg.rgb / max(bg.a, 0.0001);
  float luminance = dot(c, LUMA);
  c = (c + vec3(0.1 * uSmall * (1.0 - luminance) * strength)) * (1.0 - ring);
  c *= max(vec3(0.0), vec3(1.0) - key * 0.30 * (vec3(3.0) - 2.0 * c));
  float glint = 0.0;
  if (distance < max(8.0, 13.0 * amount)) {
    float inset = box(local - vec2(0.0, 7.0 * amount), halfSize, radius);
    c *= 1.0 - 0.06 * strength * tail(-inset / max(0.001, 3.0 * amount));
    glint = edgeGloss(max(0.0, distance), abs(normal.y), pixel) * strength;
    float y = dot(c, LUMA);
    c += glint * (0.176 * c + vec3(0.147 - 0.264 * y));
  }
  float face = mask * bg.a;
  // Over transparent content the rim still needs its highlight.
  float rim = mask * glint * 0.55 * (1.0 - bg.a);
  vec3 color = clamp(c, vec3(0.0), vec3(1.0)) * face + vec3(rim);
  float coverage = min(1.0, face + rim);
  fragColor = vec4(color, coverage + (1.0 - coverage) * outside);
}
