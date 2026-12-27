// LiquidDroid surface material, ported from library/glass/src/lens.wgsl.
// Copyright LiquidDroid contributors. Apache License 2.0.
// Changes: rewritten for Flutter's runtime effects, analytic continuous
// corners, sRGB-encoded input, and separate sharp and diffused sources.
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // pane, logical pixels
uniform float uRadius;
uniform float uPixel;   // logical size of one device pixel
uniform vec4 uMatrix;   // pane to host, linear part (a, b, c, d)
uniform vec2 uOrigin;   // pane origin in host
uniform vec2 uHost;     // host size
uniform vec4 uTint;     // rgb, amount (0 for neutral glass)
uniform float uDark;
uniform float uClear;   // 0 regular, 1 clear
uniform float uVeil;    // over 0.65 selects the reading recipe
uniform float uShadow;  // 0 none, 1 compact, 2 wide
uniform float uRefraction;
uniform vec4 uContact;  // x, y, intensity, dissipation
uniform float uDeep;    // 1 for the thick lens of Clear Large
uniform float uCount;   // 2 to 5 merges that many circles, 0 is one pane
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

vec4 source(vec2 p) {
  vec2 h = vec2(dot(uMatrix.xz, p), dot(uMatrix.yw, p)) + uOrigin;
  return texture(uSource, clamp(h, vec2(0.5), uHost - vec2(0.5)) / uHost);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 local = px - halfSize;
  float radius = clamp(uRadius, 0.0, min(halfSize.x, halfSize.y));
  float halfShort = min(halfSize.x, halfSize.y);
  vec2 side = vec2(local.x < 0.0 ? -1.0 : 1.0, local.y < 0.0 ? -1.0 : 1.0);

  // Continuous corners: the curve starts early and tightens, like a
  // superellipse. Capsules and circles keep their round ends.
  float reach0 = min(radius * 1.28, halfShort);
  float power = mix(2.0, 2.7, clamp((reach0 / max(radius, 0.001) - 1.0) / 0.28, 0.0, 1.0));
  vec2 q = abs(local) - halfSize + vec2(reach0);
  vec2 outward = max(q, vec2(0.0));
  float major = max(outward.x, outward.y);
  float inside = reach0 - max(q.x, q.y);
  vec2 normal = side * (q.x >= q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
  if (major > 0.0001) {
    vec2 u = outward / major;
    float k = pow(pow(u.x, power) + pow(u.y, power), 1.0 / power);
    vec2 slope = vec2(pow(u.x, power - 1.0), pow(u.y, power - 1.0)) / pow(k, power - 1.0);
    float steep = max(length(slope), 0.001);
    float run = major * k;
    inside = (reach0 - run) / mix(1.0, steep, smoothstep(0.0, 1.0, run / max(reach0, 0.001)));
    normal = side * slope / steep;
  }

  float group = step(1.5, uCount);
  if (group > 0.5) {
    // A smooth minimum joins the two nearest circles through a round neck.
    // The neck thins and lets go as the circles move apart.
    float pitch = max(1.0, (halfSize.x - radius) * 2.0 / (uCount - 1.0));
    float x = local.x + halfSize.x - radius;
    float first = clamp(floor(x / pitch), 0.0, uCount - 2.0);
    vec2 l = vec2(x - first * pitch, local.y);
    vec2 r = l - vec2(pitch, 0.0);
    float a = length(l);
    float b = length(r);
    float fade = 1.0 - smoothstep(2.0 * radius, 2.58 * radius, pitch);
    float k = min(radius * 1.24, 0.87 * (length(vec2(pitch, radius)) - radius)) * fade;
    float h = max(k - abs(a - b), 0.0) / max(k, 0.0001);
    float weight = a < b ? 0.5 * h * h : 1.0 - 0.5 * h * h;
    normal = mix(l / max(a, 0.001), r / max(b, 0.001), weight);
    inside = (radius - min(a, b) + (k / 6.0) * h * h * h) / max(length(normal), 0.35);
  }
  float pixel = max(abs(normal.x) + abs(normal.y), 0.0001) * uPixel;
  float alpha = clamp(0.5 + inside / pixel, 0.0, 1.0);

  // The shadow sits outside the contour, so it never dirties the glass.
  float shade = 0.0;
  if (uShadow > 0.5) {
    float large = step(1.5, uShadow);
    float d = box(local - vec2(0.0, 8.0), halfSize, radius);
    shade = tail(d / mix(4.0, 24.0, large)) * mix(0.04, 0.60, large) * 0.30;
  }
  // No early exit: Windows drivers can reject a sampler after a return.

  float compactness = 1.0 - smoothstep(24.0, 65.0, halfShort);
  float clear = mix(uClear, 0.83, group);
  float shallow = uClear * (1.0 - uDeep);
  float bevel = mix(min(0.5 * halfShort, 20.0), 18.0, shallow);
  float t = 1.0 - clamp(inside / bevel, 0.0, 1.0);
  float t2 = t * t;
  float sag = rolloff(inside, bevel);
  float peak = min(halfShort, mix(60.0, 32.5, shallow));
  peak = mix(peak, min(12.0, radius * 0.5), group) * uRefraction;

  // Reflected light and refraction travel together during a press.
  float spot = 0.0;
  float front = 0.0;
  if (uContact.z > 0.001) {
    vec2 delta = uContact.xy - px;
    float reach = max(0.5, min(1.5 * halfShort, 80.0) * (1.0 + 3.0 * uContact.w));
    float d2 = dot(delta, delta) / (reach * reach);
    spot = uContact.z * exp2(-0.564 * d2) * (1.0 - smoothstep(3.5, 5.0, d2));
    front = spot * clamp(0.5 - dot(normal, delta) / reach, 0.0, 1.0);
  }

  vec2 at = clamp(px - normal * (peak * sag * (1.0 + front * 0.17)), vec2(0.0), uSize);
  vec4 bg = source(at);
  float opaque = smoothstep(0.98, 1.0, bg.a);
  if (group > 0.5 || uClear > 0.5 && halfShort > 28.0) {
    // A second, wider sample softens low frequencies but keeps fine detail.
    // Thick glass scatters only at its rim, where the bend smears detail.
    vec2 d = group > 0.5 ? vec2(1.6) : mix(vec2(4.1, 1.9), vec2(2.9, 1.3), uDeep);
    vec2 e = vec2(d.y, -d.x);
    vec4 wide = 0.25 * (source(clamp(at + d, vec2(0.0), uSize)) + source(clamp(at - d, vec2(0.0), uSize))
        + source(clamp(at + e, vec2(0.0), uSize)) + source(clamp(at - e, vec2(0.0), uSize)));
    bg = mix(bg, wide, group > 0.5 ? 0.60 : mix(0.27, 0.75 * smoothstep(0.0, 0.5, t), uDeep));
  }
  vec3 rgb = bg.rgb / max(bg.a, 0.0001);
  float y = dot(rgb, LUMA);
  float polish = t2 * (3.0 - 2.0 * t);
  vec3 chroma = rgb - vec3(y);
  vec3 milk = mix(vec3(1.0), vec3(0.092, 0.096, 0.115), uDark);
  float lift = uVeil;
  vec3 c;
  float tinted = step(0.001, uTint.a);
  if (tinted > 0.5) {
    milk = uTint.rgb;
    lift = 0.86 * uTint.a;
    c = mix(rgb * 0.64 + milk * (0.36 * y), milk, lift);
  } else if (uVeil > 0.65 || group > 0.5) {
    // Reading panels carry their own fill density.
    float loss = uDark * y * (0.54 - 0.20 * compactness);
    float scatter = (1.0 - uDark) * (0.285 - 0.13 * compactness) * (1.0 - y);
    lift += (1.0 - uVeil) * mix(loss + scatter, 0.025 * (1.0 - y), clear) * (1.0 - 0.38 * polish);
    c = mix(vec3(y) + chroma * mix(1.20 + 0.1 * uDark, 1.06, clear), milk, lift);
  } else {
    // Grade luminance apart from chroma so a dark face can compress
    // highlights without draining the scene's color.
    float reduction = y * (halfShort <= 64.0 ? 0.40 : 0.65);
    float gain = 1.0 - reduction;
    float slope = mix(mix(0.504, gain, uDark), 0.955, clear);
    float black = 0.125 + 0.395 * (1.0 - uDark) * (1.0 - clear);
    float saturation = mix(mix(0.96, gain * (1.3 + 0.39 * reduction), uDark), 1.06, clear);
    c = vec3(black + y * slope) + saturation * chroma;
    if (uShadow > 1.5 && uClear < 0.5) {
      // A wide face scatters more light and darkens toward its shoulder.
      float shoulder = mix(0.015, 0.050 * uDark, abs(normal.y));
      c += vec3(mix(0.030 - 0.032 * y, -0.009, uDark) - shoulder * t2) - chroma * (0.032 * (1.0 - uDark));
    }
    // Not in LiquidDroid: an optional fill for text over busy scenes.
    c = mix(c, milk, uVeil);
    lift = mix(mix(0.52, 0.46, uDark), 0.125, clear);
    milk = mix(milk, vec3(1.0), clear);
  }

  // A narrow specular lobe brightens the transmitted color.
  float reflection = edgeGloss(inside, abs(normal.y), pixel) * mix(1.0, 0.52, tinted);
  vec3 exposed = c * mix(0.912, 1.267, clear) + vec3(mix(0.147, 0.20, clear));
  c = mix(c, exposed, reflection);
  float lit = clamp(spot * mix(0.14, 0.085, tinted) + front * (0.29 * t2 * t2 + 0.23 * reflection), 0.0, 1.0);
  if (lit > 0.0) {
    vec3 sat = c - vec3(dot(c, LUMA));
    float height = mix(0.40, 0.75, uDark);
    float dodgeGain = 1.0 / (1.0 - mix(height, 0.70, clear));
    vec3 dodge = clamp((c + 0.5 * sat) * dodgeGain, vec3(0.0), vec3(1.2));
    c = mix(c, dodge, lit) + 0.035 * spot * (sat + vec3(0.5));
  }
  float glint = max(lit, reflection);
  // The scene may be transparent. Never paint opaque black into it.
  float backing = max(lift, glint);
  c = mix(mix(milk, vec3(1.0), glint), c, opaque);
  c = clamp(c, vec3(0.0), vec3(1.0));
  float coverage = alpha * mix(backing, 1.0, opaque);
  fragColor = vec4(c * coverage, coverage + (1.0 - alpha) * shade);
}
