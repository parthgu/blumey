/**
 * The shader's maths on the CPU, for one frame at a time: link previews, the first
 * paint, and browsers without WebGL. Keep it in step with shaders.ts. Tests compare
 * it with frames from the app's own renderer.
 */
import { fieldSize, makeFlow, MIDDLE, type Uniforms } from "./flow";
import { colorTable, makePalette, smoothstep, TABLE_HEIGHT, TABLE_WIDTH } from "./palette";

function corner(x: number, y: number, z: number, dx: number, dy: number, dz: number) {
  let h = (x & 255) | ((y & 255) << 8) | ((z & 255) << 16);
  h ^= h >>> 16;
  h = Math.imul(h, 0x21f0aaad);
  h ^= h >>> 15;
  h = Math.imul(h, 0x735a2d97);
  h ^= h >>> 15;
  return (
    ((h & 1023) / 511.5 - 1) * dx + (((h >>> 10) & 1023) / 511.5 - 1) * dy + (((h >>> 20) & 1023) / 511.5 - 1) * dz
  );
}

const ease = (f: number) => f * f * f * (f * (f * 6 - 15) + 10);
const mix = (a: number, b: number, t: number) => a + (b - a) * t;

function hills(px: number, py: number, u: Uniforms, layer: number) {
  const n = 3 * layer;
  const qx = px + u.fractions[n];
  const qy = py + u.fractions[n + 1];
  const wx = Math.floor(qx);
  const wy = Math.floor(qy);
  const fx = qx - wx;
  const fy = qy - wy;
  const fz = u.fractions[n + 2];
  const ix = wx + u.cells[n];
  const iy = wy + u.cells[n + 1];
  const iz = u.cells[n + 2];
  const sz = ease(fz);
  const column = (ox: number, oy: number) =>
    mix(
      corner(ix + ox, iy + oy, iz, fx - ox, fy - oy, fz),
      corner(ix + ox, iy + oy, iz + 1, fx - ox, fy - oy, fz - 1),
      sz,
    );
  const sy = ease(fy);
  return mix(mix(column(0, 0), column(0, 1), sy), mix(column(1, 0), column(1, 1), sy), ease(fx)) * 1.5;
}

/** RGB from 0 to 1, row by row from the top. */
function drawField(u: Uniforms, table: Float32Array, width: number, height: number): Float32Array {
  const out = new Float32Array(width * height * 3);
  const [s0, s1, s2, s3] = u.stretch;
  for (let row = 0; row < height; row++) {
    for (let column = 0; column < width; column++) {
      const px = ((column + 0.5) / width - 0.5) * u.extent[0];
      const py = ((row + 0.5) / height - 0.5) * u.extent[1];
      const sx = s0 * px + s2 * py;
      const sy = s1 * px + s3 * py;

      const qx = sx + hills(sx * 0.9, sy * 0.9, u, 0) * 0.6 * u.flow;
      const qy = sy + hills(sx * 0.9, sy * 0.9, u, 1) * 0.6 * u.flow;
      const bx = hills(qx * 1.15, qy * 1.15, u, 2);
      const by = hills(qx * 1.15, qy * 1.15, u, 3);
      const rx = qx + bx * 0.46 * u.flow;
      const ry = qy + by * 0.46 * u.flow;

      const slope = (px + 0.45 * bx) * u.tilt[0] + (py + 0.45 * by) * u.tilt[1];
      const x = 0.5 + 0.5 * Math.tanh((hills(rx * 0.85, ry * 0.85, u, 4) * 1.15 + slope * 0.85) * 1.55);

      const smoke = smoothstep(-0.45, 0.55, hills(qx * 0.8 + 3.7, qy * 0.8 + 3.7, u, 5));
      const edge = mix(0.035, 0.2, smoke) * u.softness;
      let position = 0;
      let rim = 0;
      for (let k = 0; k < u.bands; k++) {
        const d = ((x - u.boundaries[k]) * u.crispness[k]) / edge;
        position += smoothstep(-1, 1, d);
        rim -= d * Math.exp(-0.5 * d * d);
      }
      const shade = rim * 0.75 + hills(rx * 0.9 + 1.3, ry * 0.9 + 1.3, u, 6) * 0.9;

      // Look the colour up, blending the four nearest entries.
      const tx = (position / u.bands) * (TABLE_WIDTH - 1);
      const ty = (0.5 + 0.5 * Math.min(1, Math.max(-1, shade))) * (TABLE_HEIGHT - 1);
      const x0 = Math.min(TABLE_WIDTH - 2, Math.floor(tx));
      const y0 = Math.min(TABLE_HEIGHT - 2, Math.floor(ty));
      const at = (y0 * TABLE_WIDTH + x0) * 4;
      const below = at + TABLE_WIDTH * 4;
      for (let c = 0; c < 3; c++) {
        out[(row * width + column) * 3 + c] = mix(
          mix(table[at + c], table[at + 4 + c], tx - x0),
          mix(table[below + c], table[below + 4 + c], tx - x0),
          ty - y0,
        );
      }
    }
  }
  return out;
}

/** The four samples a smooth enlargement needs along one side, and their weights. */
function cubic(from: number, to: number) {
  return Array.from({ length: to }, (_, i) => {
    const t = ((i + 0.5) / to) * from - 0.5;
    const f = t - Math.floor(t);
    const g = 1 - f;
    const w = [(g * g * g) / 6, (4 - 6 * f * f + 3 * f * f * f) / 6, 0, (f * f * f) / 6];
    w[2] = 1 - w[0] - w[1] - w[3];
    return w.map((weight, k) => ({
      weight,
      index: Math.min(from - 1, Math.max(0, Math.floor(t) - 1 + k)),
    }));
  });
}

function enlarge(small: Float32Array, [w, h]: [number, number], width: number, height: number): Float32Array {
  const wide = new Float32Array(width * h * 3);
  const across = cubic(w, width);
  for (let row = 0; row < h; row++) {
    for (let column = 0; column < width; column++) {
      for (const { weight, index } of across[column]) {
        for (let c = 0; c < 3; c++) {
          wide[(row * width + column) * 3 + c] += weight * small[(row * w + index) * 3 + c];
        }
      }
    }
  }
  const out = new Float32Array(width * height * 3);
  const down = cubic(h, height);
  for (let row = 0; row < height; row++) {
    for (const { weight, index } of down[row]) {
      for (let i = 0; i < width * 3; i++) out[row * width * 3 + i] += weight * wide[index * width * 3 + i];
    }
  }
  return out;
}

/** One frame without grain: RGB from 0 to 1, row by row from the top. */
export function drawStill(
  seed: string, time: number, width: number, height: number, { flow, tone } = MIDDLE,
): Float32Array {
  const palette = makePalette(seed, tone);
  const uniforms = makeFlow(seed, palette)(time, width, height, flow);
  const size = fieldSize(width, height);
  return enlarge(drawField(uniforms, colorTable(palette), ...size), size, width, height);
}
