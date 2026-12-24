import { fileURLToPath } from "node:url";
import { ALGORITHM_VERSION, graditarSpec } from "graditar";
import sharp from "sharp";
import { describe, expect, test } from "vitest";
import fixture from "../../../Tests/Fixtures/graditar-v1.json";
import { MIDDLE, type Tuning } from "./flow";
import { drawStill } from "./still";

/** Frames drawn by the app's renderer. scripts/make-references.sh makes them. */
const frames: [file: string, seed: string, time: number, sliders?: Partial<Tuning>][] = [
  ["ada", "ada", 1798000000],
  ["ada-later", "ada", 1798000030.5],
  ["ada-tall", "ada", 1798000000],
  ["blumey", "blumey", 0],
  ["borrow", "borrow", 1797984000],
  ["date", "12/23/2026", 1798000000],
  ["unicode", "日本語 🌊", 1798000000],
  ["email", "someone@example.com", 1798000000],
  ["ada-vivid", "ada", 1798000000, { flow: 0.3, tone: 0.8 }],
  // The speed slider is part of the time by now.
  ["date-pale", "12/23/2026", 1798000000 * 3, { flow: 2, tone: -1 }],
];

describe("matches the app", () => {
  test.each(frames)("%s", async (file, seed, time, sliders) => {
    const path = fileURLToPath(new URL(`../../test/references/${file}.png`, import.meta.url));
    const { data, info } = await sharp(path).removeAlpha().raw().toBuffer({ resolveWithObject: true });
    const drawn = drawStill(seed, time, info.width, info.height, { ...MIDDLE, ...sliders });
    let sum = 0;
    let worst = 0;
    for (let i = 0; i < data.length; i++) {
      const difference = Math.abs(data[i] - drawn[i] * 255);
      sum += difference;
      worst = Math.max(worst, difference);
    }
    // The app adds a random step of up to 1 out of 255 to hide banding.
    expect(worst).toBeLessThan(2.5);
    expect(sum / data.length).toBeLessThan(0.6);
  });
});

test("uses the same graditar as the app", () => {
  expect(ALGORITHM_VERSION).toBe(fixture.algorithmVersion);
  for (const { seed, options, spec } of fixture.cases) {
    expect(graditarSpec(seed, options as object).colors, seed).toEqual(spec.colors);
  }
});
