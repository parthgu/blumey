import { headers } from "next/headers";
import { cleanSeed, dailySeed } from "@/lib/seed";
import { stillImage } from "@/lib/stillImage";

/** What the server can tell about a visit before the browser has said anything. */
export async function visitor(searchParams: Promise<Record<string, string | string[] | undefined>>) {
  const requestHeaders = await headers();
  const firstSeed = cleanSeed((await searchParams).seed);
  // Vercel's guess at the visitor's time zone. The browser corrects it if need be.
  const firstToday = dailySeed(requestHeaders.get("x-vercel-ip-timezone") ?? undefined);
  const still = await stillImage(firstSeed || firstToday, Date.now() / 1000, 192, 125);
  return {
    firstSeed,
    firstToday,
    /** A small frame for the first Mac, shown until the moving one is ready. */
    still: `data:image/jpeg;base64,${still.toString("base64")}`,
  };
}

export type Visitor = Awaited<ReturnType<typeof visitor>>;
