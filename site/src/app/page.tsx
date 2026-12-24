import type { Metadata } from "next";
import { Home } from "@/components/Home";
import { cleanSeed, dailySeed, pageTitle } from "@/lib/seed";
import { visitor } from "@/lib/visitor";

export async function generateMetadata({ searchParams }: PageProps<"/">): Promise<Metadata> {
  const seed = cleanSeed((await searchParams).seed);
  const title = pageTitle(seed);
  const description = "a slowly flowing gradient, grown from a word. the same word always gives the same colours.";
  const image = {
    url: `/preview?seed=${encodeURIComponent(seed || dailySeed())}`,
    width: 1200,
    height: 630,
    alt: `The gradient for ${seed || "today"}`,
  };
  return {
    title,
    description,
    alternates: { canonical: "/" },
    // Shared links can hold names, so only the plain page belongs in search results.
    robots: seed ? { index: false } : undefined,
    openGraph: { title, description, siteName: "blumey", type: "website", images: [image] },
    twitter: { card: "summary_large_image", title, description, images: [image] },
  };
}

export default async function Page({ searchParams }: PageProps<"/">) {
  return <Home {...await visitor(searchParams)} />;
}
