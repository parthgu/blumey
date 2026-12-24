import { NextResponse } from "next/server";

/** Every download button leads here, so a new version can go out without touching the page. */
export function GET() {
  // The releases page, until there is a file to point at.
  return NextResponse.redirect("https://github.com/parthgu/blumey/releases/latest");
}
