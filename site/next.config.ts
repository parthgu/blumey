import type { NextConfig } from "next";

const config: NextConfig = {
  // Put the title and preview image in the first bytes of every page. By default
  // Next.js sends them late to clients it doesn't know, and some chat apps miss them.
  htmlLimitedBots: /.*/,
  poweredByHeader: false,
};

export default config;
