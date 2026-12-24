import { GRAIN } from "./flow";

export const GRAIN_SIDE = 512;

/**
 * A tile of fine grain, as an image address. White or black pixels at a faint
 * opacity: white lightens, black darkens. Laid over the gradient at the screen's
 * full resolution, like the app's GrainLayer.
 */
export function grainTile(): string {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = GRAIN_SIDE;
  const context = canvas.getContext("2d");
  if (!context) return "";
  const image = context.createImageData(GRAIN_SIDE, GRAIN_SIDE);
  for (let i = 0; i < image.data.length; i += 4) {
    const noise = Math.random() + Math.random() - 1;
    image.data.fill(noise > 0 ? 255 : 0, i, i + 3);
    // White moves a colour by (1 - c), black by c: half as far as adding the noise
    // would, on average. Doubling makes up for it.
    image.data[i + 3] = Math.abs(noise) * GRAIN * 2 * 255 + Math.random() - 0.5;
  }
  context.putImageData(image, 0, 0);
  return canvas.toDataURL();
}
