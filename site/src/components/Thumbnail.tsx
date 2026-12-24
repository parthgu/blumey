"use client";

import { useEffect, useRef } from "react";
import { drawStill } from "@/gradient/still";

/** A small still, drawn here so that a seed never has to leave the page. */
export function Thumbnail({ seed, width = 116, height = 72 }: { seed: string; width?: number; height?: number }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    // The moment the app's Favourites use.
    const rgb = drawStill(seed, 0, width, height);
    const image = new ImageData(width, height);
    for (let i = 0; i < width * height; i++) {
      for (let c = 0; c < 3; c++) image.data[4 * i + c] = rgb[3 * i + c] * 255;
      image.data[4 * i + 3] = 255;
    }
    canvas.current?.getContext("2d")?.putImageData(image, 0, 0);
  }, [seed, width, height]);
  return <canvas ref={canvas} width={width} height={height} />;
}
