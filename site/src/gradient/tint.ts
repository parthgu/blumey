import { makePalette } from "./palette";

/** A seed's colours in the right order and no more than that, for the moment before its picture is drawn. */
export function roughly(seed: string): string {
  const { colors } = makePalette(seed);
  return `linear-gradient(115deg, ${colors.map((c) => `oklab(${c.l.toFixed(3)} ${c.a.toFixed(3)} ${c.b.toFixed(3)})`).join(", ")})`;
}
