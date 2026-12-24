/**
 * How one seed moves. A port of Sources/GradientRenderer/Flow.swift.
 *
 * Everything that depends on time is worked out here in double precision, and
 * reaches the GPU as small numbers. Seconds since 1970 are too big for its floats.
 */
import { graditarSpec } from "graditar";
import type { Palette } from "./palette";

/** The noise repeats every 256 cells, so time can wrap there without a jump. */
const PERIOD = 256;
/** Cells per second along the time axis, one for each noise layer. */
const RATES = [0.047, 0.041, 0.059, 0.053, 0.031, 0.037, 0.029];
export const LAYERS = RATES.length;
/** How far grain may move a colour value, from 0 to 1. */
export const GRAIN = 0.022;

export interface Uniforms {
  /** Column by column. */
  stretch: Float32Array;
  boundaries: Float32Array;
  crispness: Float32Array;
  /** x, y and time within a cell, three numbers a layer. */
  fractions: Float32Array;
  /** The whole-number cell, three numbers a layer. */
  cells: Int32Array;
  extent: [number, number];
  tilt: [number, number];
  bands: number;
  flow: number;
  softness: number;
}

/** Seeded numbers from 0 to 1, the same stream graditar draws its colours from. */
function seedStream(seed: string) {
  let h = 0x9e3779b9;
  for (let i = 0; i < seed.length; i++) {
    h = Math.imul(h ^ seed.charCodeAt(i), 0x5bd1e995);
    h = (h << 13) | (h >>> 19);
  }
  const hash = mix(h ^ seed.length);
  return (n: number) => mix((hash + Math.imul(n + 1, 0x9e3779b9)) | 0) / 4294967296;
}

function mix(h: number) {
  h ^= h >>> 16;
  h = Math.imul(h, 0x21f0aaad);
  h ^= h >>> 15;
  h = Math.imul(h, 0x735a2d97);
  h ^= h >>> 15;
  return h >>> 0;
}

function wrapped(v: number, period: number) {
  const r = v % period;
  return r < 0 ? r + period : r;
}

/** What the app's sliders change. In the middle, the seed decides. */
export interface Tuning {
  speed: number;
  flow: number;
  tone: number;
  /** Added to the time, so that a new speed doesn't move the picture. */
  offset: number;
}

export const MIDDLE: Tuning = { speed: 1, flow: 1, tone: 0, offset: 0 };

/** `amount` is the flow slider. */
export type Flow = (time: number, width: number, height: number, amount?: number) => Uniforms;

export function makeFlow(seed: string, palette: Palette): Flow {
  const { traits } = graditarSpec(seed);
  // graditar uses indices below 40 of this stream for colour.
  const unit = seedStream(seed);
  const shift = traits.layout * 97;
  const layers = RATES.map((rate, i) => {
    const angle = unit(51 + 5 * i) * 2 * Math.PI;
    const drift = 0.008 + 0.012 * unit(52 + 5 * i);
    return {
      origin: [unit(48 + 5 * i) * PERIOD + shift, unit(49 + 5 * i) * PERIOD, unit(50 + 5 * i) * PERIOD],
      speed: [Math.cos(angle) * drift, Math.sin(angle) * drift, rate],
    };
  });
  const stretchAngle = unit(40) * Math.PI;
  const tiltAngle = unit(41) * 2 * Math.PI;
  const speed = 0.85 + 0.3 * unit(42);
  const flow = 0.85 + 0.3 * unit(43);
  const softness = 0.75 + 0.5 * traits.softness;
  const zoom = 1.12 + (0.24 * (traits.spots - 0.25)) / 0.75 + 0.1 * (traits.spread - 0.5);

  /** `time` is in seconds since 1970, already scaled by the speed slider. */
  return (time, width, height, amount = 1) => {
    const t = time * speed;

    const angle = stretchAngle + (wrapped(t, 1400) / 1400) * 2 * Math.PI;
    const c = Math.cos(angle);
    const s = Math.sin(angle);
    const [long, short] = [0.55, 1.35];
    const across = (long - short) * c * s;

    const lean = tiltAngle - (wrapped(t, 620) / 620) * 2 * Math.PI;

    const fractions = new Float32Array(LAYERS * 3);
    const cells = new Int32Array(LAYERS * 3);
    layers.forEach((layer, i) => {
      for (let axis = 0; axis < 3; axis++) {
        const v = wrapped(layer.origin[axis] + layer.speed[axis] * t, PERIOD);
        cells[3 * i + axis] = Math.floor(v);
        fractions[3 * i + axis] = v - Math.floor(v);
      }
    });

    const padded = (values: number[], filler: number) =>
      new Float32Array([0, 1, 2, 3].map((i) => values[i] ?? filler));
    const side = Math.sqrt(width * height);
    return {
      stretch: new Float32Array([long * c * c + short * s * s, across, across, long * s * s + short * c * c]),
      boundaries: padded(palette.boundaries, 9),
      crispness: padded(palette.crispness, 1),
      fractions,
      cells,
      // The amount of picture stays the same whatever the window's shape.
      extent: [(width / side) * zoom, (height / side) * zoom],
      tilt: [Math.cos(lean), Math.sin(lean)],
      bands: palette.boundaries.length,
      flow: flow * amount,
      softness,
    };
  };
}

/** Longest side of the low-resolution pass. */
const FIELD_SIZE = 640;

/** The size to draw the colour field at, for a picture of a given size. */
export function fieldSize(width: number, height: number): [number, number] {
  const scale = Math.min(1, FIELD_SIZE / Math.max(width, height));
  // Steps of 16 avoid a new texture for every pixel of a window resize.
  const side = (v: number) => Math.max(16, Math.ceil((v * scale) / 16) * 16);
  return [side(width), side(height)];
}
