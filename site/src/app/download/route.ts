import { NextResponse } from "next/server";

/** Every download button leads here, so a new version can go out without touching the page. */
export function GET() {
  return NextResponse.redirect("https://github.com/parthgu/blumey/releases/latest/download/blumey.dmg");
}
