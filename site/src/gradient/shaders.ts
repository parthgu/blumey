/**
 * The GPU code: Sources/GradientRenderer/Shader.swift in WebGL's language. The app
 * and this page must draw the same picture, so change them together.
 */
import { LAYERS } from "./flow";

const header = `#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;
`;

/** One triangle that covers the whole canvas. */
export const vertexShader = `${header}
void main() {
  vec2 uv = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
  gl_Position = vec4(uv * 2.0 - 1.0, 0.0, 1.0);
}`;

const scramble = `
uint scramble(uint x) {
  x ^= x >> 16; x *= 0x21f0aaadu;
  x ^= x >> 15; x *= 0x735a2d97u;
  return x ^ (x >> 15);
}`;

/** The colour field, drawn small. Its first row is the top of the picture. */
export const fieldShader = `${header}
uniform vec2 size;
uniform mat2 stretch;
uniform vec4 boundaries;
uniform vec4 crispness;
uniform vec3 fractions[${LAYERS}];
uniform ivec3 cells[${LAYERS}];
uniform vec2 extent;
uniform vec2 tilt;
uniform float bands;
uniform float flow;
uniform float softness;
uniform sampler2D palette;
out vec4 color;
${scramble}

float corner(ivec3 cell, vec3 toPoint) {
  uvec3 c = uvec3(cell & 255);
  uint h = scramble(c.x | (c.y << 8) | (c.z << 16));
  vec3 g = vec3(h & 1023u, (h >> 10) & 1023u, (h >> 20) & 1023u) / 511.5 - 1.0;
  return dot(g, toPoint);
}

// Smooth random hills, roughly -1 to 1. Repeats every 256 cells.
float hills(vec2 p, int layer) {
  vec3 q = vec3(p, 0.0) + fractions[layer];
  vec3 whole = floor(q), f = q - whole;
  ivec3 i = ivec3(whole) + cells[layer];
  vec3 s = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  vec4 low, high;
  for (int k = 0; k < 4; k++) {
    ivec3 o = ivec3(k & 1, k >> 1, 0);
    low[k] = corner(i + o, f - vec3(o));
    o.z = 1;
    high[k] = corner(i + o, f - vec3(o));
  }
  vec4 z = mix(low, high, s.z);
  vec2 y = mix(z.xy, z.zw, s.y);
  return mix(y.x, y.y, s.x) * 1.5;
}

void main() {
  vec2 p = (gl_FragCoord.xy / size - 0.5) * extent;
  vec2 s = stretch * p;

  // Bend space, then bend it again by the result, the way ink folds.
  vec2 a = vec2(hills(s * 0.9, 0), hills(s * 0.9, 1));
  vec2 q = s + a * 0.60 * flow;
  vec2 b = vec2(hills(q * 1.15, 2), hills(q * 1.15, 3));
  vec2 r = q + b * 0.46 * flow;

  float height = hills(r * 0.85, 4) * 1.15 + dot(p + 0.45 * b, tilt) * 0.85;
  // Spread the heights evenly, so each colour covers its share.
  float x = 0.5 + 0.5 * tanh(height * 1.55);

  // Edges range from tight folds to smoke, and change along their length.
  float smoke = smoothstep(-0.45, 0.55, hills(q * 0.8 + 3.7, 5));
  float width = mix(0.035, 0.20, smoke) * softness;

  float position = 0.0, rim = 0.0;
  for (int k = 0; k < int(bands); k++) {
    float d = (x - boundaries[k]) * crispness[k] / width;
    position += smoothstep(-1.0, 1.0, d);
    // Light on the near side of an edge, deep on the far side.
    rim -= d * exp(-0.5 * d * d);
  }
  float shade = rim * 0.75 + hills(r * 0.9 + 1.3, 6) * 0.9;

  vec2 at = vec2(position / bands, 0.5 + 0.5 * clamp(shade, -1.0, 1.0));
  vec2 entries = vec2(textureSize(palette, 0));
  color = vec4(texture(palette, (at * (entries - 1.0) + 0.5) / entries).rgb, 1.0);
}`;

/** Lays the outgoing picture over the new one while a crossfade runs. */
export const fadeShader = `${header}
uniform vec2 size;
uniform float strength;
uniform sampler2D old;
out vec4 color;
void main() { color = vec4(texture(old, gl_FragCoord.xy / size).rgb, strength); }`;

/** Scales the field to full size and turns it the right way up. */
export const finishShader = `${header}
uniform vec2 size;
uniform float grain;
uniform sampler2D field;
out vec4 color;
${scramble}
void main() {
  vec2 uv = vec2(gl_FragCoord.x, size.y - gl_FragCoord.y) / size;
  // Bicubic scaling in four samples. Plain linear scaling shows a faint grid.
  vec2 cells = vec2(textureSize(field, 0));
  vec2 t = uv * cells - 0.5;
  vec2 f = fract(t);
  t -= f;
  vec2 f2 = f * f, f3 = f2 * f;
  vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
  vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
  vec2 w3 = f3 / 6.0;
  vec2 w2 = 1.0 - w0 - w1 - w3;
  vec2 g0 = w0 + w1, g1 = w2 + w3;
  vec2 h0 = (t - 0.5 + w1 / g0) / cells, h1 = (t + 1.5 + w3 / g1) / cells;
  vec3 smoothed =
    g0.y * (g0.x * texture(field, h0).rgb + g1.x * texture(field, vec2(h1.x, h0.y)).rgb) +
    g1.y * (g0.x * texture(field, vec2(h0.x, h1.y)).rgb + g1.x * texture(field, h1).rgb);

  // Grain stays put: moving grain reads as video noise. The one-step dither hides
  // banding even with grain turned off.
  uvec2 pixel = uvec2(gl_FragCoord.x, size.y - gl_FragCoord.y);
  uint h = scramble(pixel.x + scramble(pixel.y));
  float noise = float(h & 0xffffu) / 65535.0 + float(h >> 16) / 65535.0 - 1.0;
  color = vec4(smoothed + noise * (grain + 1.0 / 255.0), 1.0);
}`;
