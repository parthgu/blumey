import type { NextRequest } from "next/server";
import { cleanSeed } from "@/lib/seed";
import { stillImage } from "@/lib/stillImage";

/**
 * One frame of a seed. This is what chat apps show under a shared link.
 *
 * It holds no text: a link's title already has the seed, and drawing any language
 * would need its fonts.
 */
export async function GET(request: NextRequest) {
  const seed = cleanSeed(request.nextUrl.searchParams.get("seed"));
  if (!seed) return new Response(null, { status: 404 });
  // Any fixed moment will do. This is the one the app's Favourites use.
  const image = await stillImage(seed, 0, 1200, 630);
  return new Response(new Uint8Array(image), {
    headers: { "Content-Type": "image/jpeg", "Cache-Control": "public, max-age=31536000, immutable" },
  });
}
