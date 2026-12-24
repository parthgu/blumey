import type { ReactNode } from "react";
import { DownloadButton } from "./DownloadButton";
import { CheckIcon } from "./icons";

const INCLUDED = ["unlimited wallpapers", "a new one every day", "custom settings", "all your displays", "the source code"];

/** What it costs, in a Mac window, on top of the wallpaper it is given. */
export function Price({ children }: { children: ReactNode }) {
  return (
    <section id="price" className="price">
      {children}
      <p className="tag">pricing</p>
      <h2 className="title">pay nothing, keep it</h2>
      <p className="lead">open source, if you want to look inside.</p>

      <div className="window">
        <div className="lights" aria-hidden><i /><i /><i /></div>
        <div className="sheet">
          <h3>blumey</h3>
          <p className="lead">a moving wallpaper for your mac</p>
          <p className="small">best for looking at</p>
          <hr />
          <p className="amount">$0</p>
          <p className="mb-4 text-sm">macos 14 or later</p>
          <DownloadButton />
          <hr />
          <div className="includes">
            <p>includes</p>
            <ul>
              {INCLUDED.map((one) => <li key={one}><CheckIcon />{one}</li>)}
            </ul>
          </div>
        </div>
      </div>
    </section>
  );
}
