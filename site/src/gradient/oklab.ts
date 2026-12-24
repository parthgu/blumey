/** Colour maths. A port of Sources/GraditarKit/OKLab.swift. */

/** A colour in OKLab, a space where equal distances look equally different. */
export interface OKLab {
  l: number;
  a: number;
  b: number;
}

export function fromLCh(l: number, chroma: number, hueDegrees: number): OKLab {
  const h = (hueDegrees * Math.PI) / 180;
  return { l, a: chroma * Math.cos(h), b: chroma * Math.sin(h) };
}

export function fromHex(hex: string): OKLab {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const s = parseInt(hex.slice(i, i + 2), 16) / 255;
    return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  const l_ = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m_ = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s_ = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return {
    l: 0.2104542553 * l_ + 0.793617785 * m_ - 0.0040720468 * s_,
    a: 1.9779984951 * l_ - 2.428592205 * m_ + 0.4505937099 * s_,
    b: 0.0259040371 * l_ + 0.7827717662 * m_ - 0.808675766 * s_,
  };
}

export const chroma = (c: OKLab) => Math.sqrt(c.a * c.a + c.b * c.b);

export function hueDegrees(c: OKLab) {
  const h = (Math.atan2(c.b, c.a) * 180) / Math.PI;
  return h < 0 ? h + 360 : h;
}

/** Linear-light sRGB with the chroma scaled by `k`. Can fall outside 0 to 1. */
function linear({ l, a, b }: OKLab, k: number) {
  const l_ = (l + 0.3963377774 * a * k + 0.2158037573 * b * k) ** 3;
  const m_ = (l - 0.1055613458 * a * k - 0.0638541728 * b * k) ** 3;
  const s_ = (l - 0.0894841775 * a * k - 1.291485548 * b * k) ** 3;
  return [
    4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
    -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
    -0.0041960863 * l_ - 0.7034186147 * m_ + 1.707614701 * s_,
  ];
}

const inGamut = (rgb: number[]) => rgb.every((v) => v >= -0.0005 && v <= 1.0005);

function encode(v: number) {
  const x = Math.min(1, Math.max(0, v));
  return x <= 0.0031308 ? 12.92 * x : 1.055 * x ** (1 / 2.4) - 0.055;
}

/** Gamma-encoded sRGB from 0 to 1. Chroma is reduced until the colour fits. */
export function encodedSRGB(c: OKLab): number[] {
  let rgb = linear(c, 1);
  if (!inGamut(rgb)) {
    let lo = 0;
    let hi = 1;
    for (let i = 0; i < 12; i++) {
      const mid = (lo + hi) / 2;
      if (inGamut(linear(c, mid))) lo = mid;
      else hi = mid;
    }
    rgb = linear(c, lo);
  }
  return rgb.map(encode);
}
