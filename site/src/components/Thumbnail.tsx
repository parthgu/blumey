"use client";

import { useEffect, useRef } from "react";
import { MIDDLE } from "@/gradient/flow";
import { drawStill } from "@/gradient/still";

interface Props {
  seed: string;
  tone?: number;
  width?: number;
  height?: number;
}

/** A small still, drawn here so that a seed never has to leave the page. */
export function Thumbnail({ seed, tone = 0, width = 116, height = 72 }: Props) {
  const canvas = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    // Each in its own turn, so that a row of them never holds up a slider.
    const timer = setTimeout(() => {
      // The moment the app's Favourites use.
      const rgb = drawStill(seed, 0, width, height, { ...MIDDLE, tone });
      const image = new ImageData(width, height);
      for (let i = 0; i < width * height; i++) {
        for (let c = 0; c < 3; c++) image.data[4 * i + c] = rgb[3 * i + c] * 255;
        image.data[4 * i + 3] = 255;
      }
      canvas.current?.getContext("2d")?.putImageData(image, 0, 0);
    });
    return () => clearTimeout(timer);
  }, [seed, tone, width, height]);
  return <canvas ref={canvas} width={width} height={height} />;
}
