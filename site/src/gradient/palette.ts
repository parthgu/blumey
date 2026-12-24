/**
 * A seed's colours, in the order they sit next to each other on screen.
 * A port of Sources/GradientRenderer/Palette.swift, which explains the choices.
 */
import { graditarSpec } from "graditar";
import { chroma, encodedSRGB, fromHex, fromLCh, hueDegrees, type OKLab } from "./oklab";

export interface Palette {
  colors: OKLab[];
  /** Where one colour hands over to the next, from 0 to 1. */
  boundaries: number[];
  /** How quickly each pair hands over. */
  crispness: number[];
}

export function smoothstep(a: number, b: number, x: number) {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
}

/** Degrees around the hue circle from one colour to another, the short way. */
function turn(from: OKLab, to: OKLab) {
  const d = hueDegrees(to) - hueDegrees(from);
  return d > 180 ? d - 360 : d < -180 ? d + 360 : d;
}

/**
 * `tone` moves graditar's own tone trait: -1 is the palest the seed can be, 0 its own,
 * 1 the most vivid. The order stays that of the untouched seed, so it can't jump.
 */
export function makePalette(seed: string, tone = 0): Palette {
  const spec = graditarSpec(seed);
  const own = spec.traits.tone;
  const toned = tone ? graditarSpec(seed, { tone: own + (tone > 0 ? 1 - own : own) * tone }) : spec;
  const labs = spec.colors.map(fromHex);
  const hues = labs.map(hueDegrees);
  const order = labs.map((_, i) => i).sort((i, j) => hues[i] - hues[j]);

  // Cut the hue circle at its widest gap, so the widest jump never happens on
  // screen. When two gaps are close, cut the one that blends through olive.
  const costs = order.map((from, i) => {
    let gap = hues[order[(i + 1) % order.length]] - hues[from];
    if (gap < 0) gap += 360;
    const middle = hues[from] + gap / 2;
    return gap + 12 * Math.cos(((middle - 115) * Math.PI) / 180);
  });
  const cut = costs.indexOf(Math.max(...costs));
  const cutOrder = [...order.slice(cut + 1), ...order.slice(0, cut + 1)];

  const colors = cutOrder.map((i) => fromHex(toned.colors[i]));
  // graditar paints the first colour behind everything, so it leads here too.
  const weights = cutOrder.map((i) => (i === 0 ? 1.7 : 1));
  const total = weights.reduce((sum, w) => sum + w, 0);
  let sum = 0;
  return {
    colors,
    boundaries: weights.slice(0, -1).map((w) => (sum += w / total)),
    crispness: colors.slice(1).map((c, i) => 1 + 1.1 * smoothstep(70, 140, Math.abs(turn(colors[i], c)))),
  };
}

/** Mixes in OKLab, bending around grey when the hues are far apart. */
function blend(from: OKLab, to: OKLab, t: number): OKLab {
  const mix = (x: number, y: number) => x + (y - x) * t;
  const l = mix(from.l, to.l);
  const a = mix(from.a, to.a);
  const b = mix(from.b, to.b);
  const ends = mix(chroma(from), chroma(to));
  const degrees = turn(from, to);
  const wide = smoothstep(60, 120, Math.abs(degrees));
  const arc = fromLCh(l, ends * (1 - 0.35 * Math.sin(Math.PI * t)), hueDegrees(from) + degrees * t);
  return { l, a: a + (arc.a - a) * wide, b: b + (arc.b - b) * wide };
}

/** -1 is deep, 0 the exact palette colour, 1 light. */
function shaded(c: OKLab, shade: number): OKLab {
  const deep = Math.max(0, -shade);
  const light = Math.max(0, shade);
  const hue = hueDegrees(c);
  const strength = chroma(c);
  const warm = smoothstep(45, 72, hue) * (1 - smoothstep(118, 140, hue));
  const pale = 1 - smoothstep(0.08, 0.2, strength);
  return fromLCh(
    c.l - deep * (0.085 - 0.04 * Math.max(warm, pale)) + 0.06 * light * Math.min(1, (1 - c.l) / 0.3),
    strength * (1 + (0.1 + 0.25 * warm + 0.45 * pale) * deep - 0.06 * light),
    hue - 14 * warm * deep,
  );
}

export const TABLE_WIDTH = 192;
export const TABLE_HEIGHT = 33;

/** Every colour the picture can use, as RGBA from 0 to 1: position across, shade down. */
export function colorTable({ colors }: Palette): Float32Array {
  const table = new Float32Array(TABLE_WIDTH * TABLE_HEIGHT * 4);
  for (let x = 0; x < TABLE_WIDTH; x++) {
    const position = (x / (TABLE_WIDTH - 1)) * (colors.length - 1);
    const i = Math.min(colors.length - 2, Math.floor(position));
    const color = blend(colors[i], colors[i + 1], position - i);
    for (let y = 0; y < TABLE_HEIGHT; y++) {
      const rgb = encodedSRGB(shaded(color, (y / (TABLE_HEIGHT - 1)) * 2 - 1));
      table.set([...rgb, 1], (y * TABLE_WIDTH + x) * 4);
    }
  }
  return table;
}
