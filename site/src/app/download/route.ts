import { NextResponse, type NextRequest } from "next/server";

/** Every download button leads here, so a new version can go out without touching the page. */
export function GET(request: NextRequest) {
  // A phone has no use for the file. Links from elsewhere, such as the README, lead here too.
  if (/iPhone|iPad|iPod|Android|Mobile/.test(request.headers.get("user-agent") ?? "")) {
    return NextResponse.redirect(new URL("/", request.url));
  }
  return NextResponse.redirect("https://github.com/parthgu/blumey/releases/latest/download/blumey.dmg");
}
