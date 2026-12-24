import type { GradientView } from "@/gradient/view";

/** Hands over what a gradient shows right now as a file. It never leaves the browser. */
export async function saveImage(view: GradientView | null, seed: string) {
  const file = await view?.snapshot();
  if (!file) return;
  const link = document.createElement("a");
  link.href = URL.createObjectURL(file);
  link.download = `blumey-${seed.replace(/[/:\\]/g, "-")}.png`;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
}
