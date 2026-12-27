// Pearl, translated from LiquidDroid's library/glass/src/gallery/pearl.wgsl.
// Copyright LiquidDroid contributors. Apache License 2.0.
// Changes: rewritten for Flutter, with a fixed line width instead of derivatives.
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uNight;  // 0 daylight, 1 night
uniform float uPan;    // sideways drift

out vec4 fragColor;

float sheen(float x) {
  return exp2(-x * x);
}

vec3 hem(vec3 dst, vec3 src, float dist, vec3 glint, float intensity) {
  float w = 0.00125;
  float crest = 0.86 * sheen(dist / w) + 0.14 * sheen(dist / (2.35 * w));
  vec3 color = mix(dst, src, 1.0 - smoothstep(-w, w, dist));
  return mix(color, glint, intensity * crest);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float night = uNight;
  float span = mix(0.46, clamp(uSize.x / uSize.y, 0.29, 1.45), 0.58);
  float x = (uv.x - 0.5) * span + 0.23 + 0.093 * uPan;
  float y = uv.y;
  vec3 pearl = mix(vec3(1.,0.986,0.95),vec3(0.68,0.74,1.),night);
  vec3 shell = mix(vec3(0.926,0.89,0.845),vec3(0.29,0.31,0.493),night);
  vec3 honey = mix(vec3(0.881,0.703,0.444),vec3(0.237,0.211,0.339),night);
  vec3 umber = mix(vec3(0.322,0.205,0.152),vec3(0.070,0.067,0.122),night);
  vec3 smoke = mix(vec3(0.422,0.324,0.344),vec3(0.135,0.137,0.244),night);
  vec3 steel = mix(vec3(0.359,0.418,0.523),vec3(0.256,0.305,0.482),night);
  vec3 ink = mix(vec3(0.088,0.084,0.143),vec3(0.014,0.019,0.052),night);

  // A bowl of cool blue light below the folds.
  float curl = x-0.477 + 0.256*sheen((y-0.895)*4.92);
  vec3 cool = mix(ink,steel,0.19+0.80*smoothstep(-0.024,0.174,curl));
  float bounce = sheen((y-0.722)*4.6) * smoothstep(-0.038,0.135,curl);
  vec3 rgb = mix(cool,mix(pearl,shell,night),bounce*(0.98-0.58*night));
  float ret = sheen((curl+0.035)*7.94)*(1.-0.62*smoothstep(.675,.944,y));
  vec3 shadow = mix(ink,smoke,0.23*sheen((y-0.67)*6.));
  shadow = mix(shadow,mix(steel,shell,0.715),ret*(0.97-0.485*night));
  float upper = 1.-smoothstep(0.493,0.919,y);
  rgb = hem(rgb,shadow,curl,pearl,0.19+0.76*upper);

  // A pair of counter-turning silk fans. Light pools on the far
  // side of the first fan and deepens under the shadow of its neighbor.
  float fan = x-0.466+0.472*smoothstep(0.443,0.829,y)+0.015*sheen((y-0.674)*17.);
  float high = 1.-smoothstep(0.483,0.834,y);
  vec3 base = mix(ink,smoke,0.12+0.88*high);
  vec3 warmth = mix(vec3(0.779,0.637,0.494),vec3(0.20,0.215,0.348),night);
  vec3 silk = mix(base,warmth,high*sheen((y-0.412)*4.9));
  silk = mix(silk,shell,(0.99-0.54*night)*smoothstep(-0.04,0.516,x)*high);
  rgb = hem(rgb,silk,fan,pearl,0.21+0.79*high);
  float lip = y-0.501+0.064*sheen((x-0.073)*8.4)+0.117*sheen((x-0.509)*21.);
  float gap = x-0.456+0.472*smoothstep(0.098,0.481,y)-0.017*sheen((y+0.022)*11.);
  vec3 bowl = mix(umber,smoke,0.26*sheen((lip+0.131)*11.));
  float gleam = smoothstep(0.014,0.446,gap+0.6*lip);
  vec3 shade = mix(bowl,shell,0.06+0.94*gleam);
  shade = mix(shade,honey,0.29*sheen(x*4.8)*sheen(lip*14.)*(1.-night));
  rgb *= 1.-(0.20+0.28*night)*sheen((lip-0.010)*34.);
  rgb = hem(rgb,shade,lip,pearl,0.62+0.37*sheen((x-0.32)*4.5));

  // The champagne ribbon casts an amber reflection across the inner
  // surface. A second grazing line gives its rolled edge a little depth.
  float arc = x - 0.246*sheen((y-0.088)*5.16) + 0.079*sheen((y+0.029)*23.) + 0.024*smoothstep(0.235,0.552,y);
  float rim = gap - 0.047*sheen((y-0.246)*12.2);
  float hit = sheen((rim+0.026)*11.2);
  vec3 inner = mix(mix(umber,shell,0.065),honey,(0.78-0.65*night)*sheen((y-0.359)*9.6));
  inner = mix(inner,shell,hit*(1.-0.29*night));
  inner *= 1.-0.17*sheen((arc-0.021)*14.);
  rgb *= 1.-0.18*sheen((rim-0.028)*17.);
  rgb = hem(rgb,inner,rim,pearl,0.86);

  float broad = sheen((arc+0.029)*10.28)*(0.83+0.17*smoothstep(0.,0.264,x));
  float flank = 0.26+0.62*smoothstep(0.079,0.242,y);
  vec3 front = mix(umber,honey,flank);
  front = mix(front,shell,broad*(0.93-0.28*night));
  float crown = sheen((y+0.036)*12.);
  front = mix(front,mix(shell,ink,night),crown*0.22);
  front = mix(front,pearl,0.17*sheen((arc+0.02)*37.));
  front *= 1.-(0.33+0.11*night)*sheen(arc*139.);
  front = mix(front,pearl,0.74*sheen((arc+0.009)*768.));
  rgb = hem(rgb,front,arc,pearl,0.42);

  // Not in LiquidDroid: soft colored light that rises out of the folds at
  // night, brightest along their crests.
  if (uNight > 0.5) {
    vec2 p = vec2((uv.x - 0.5) * uSize.x / uSize.y, uv.y);
    float sway = 0.05 * uPan;
    float teal = exp(-7.0 * dot(p - vec2(-0.20 + sway, 0.16), p - vec2(-0.20 + sway, 0.16)));
    float violet = exp(-6.0 * dot(p - vec2(0.24 - sway, 0.44), p - vec2(0.24 - sway, 0.44)));
    float ember = exp(-8.0 * dot(p - vec2(-0.12 - sway, 0.86), p - vec2(-0.12 - sway, 0.86)));
    vec3 glow = teal * vec3(0.05, 0.62, 0.66) + violet * vec3(0.46, 0.22, 0.98) + ember * vec3(0.98, 0.34, 0.24);
    float light = dot(rgb, vec3(0.299, 0.587, 0.114));
    rgb = rgb * (0.30 + 0.85 * glow) + glow * (0.035 + 0.30 * light);
  }

  // Dither hides banding in the long gradients.
  vec2 cell = floor(FlutterFragCoord().xy);
  float noise = fract(52.982 * fract(dot(cell, vec2(0.06711, 0.00584)))) - 0.5;
  fragColor = vec4(clamp(rgb + vec3(noise / 102.0), vec3(0.0), vec3(1.0)), 1.0);
}
