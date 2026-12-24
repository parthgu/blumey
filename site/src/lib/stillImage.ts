import sharp from "sharp";
import { drawStill } from "@/gradient/still";

/** One frame of a seed as a JPEG. For the server only. */
export function stillImage(seed: string, time: number, width: number, height: number) {
  // A random step either way hides the bands that smooth colour gets in eight bits.
  const pixels = Uint8ClampedArray.from(drawStill(seed, time, width, height), (v) => v * 255 + Math.random() - 0.5);
  return sharp(pixels, { raw: { width, height, channels: 3 } })
    .jpeg({ quality: 90, chromaSubsampling: "4:4:4" })
    .toBuffer();
}
