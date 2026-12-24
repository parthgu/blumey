import type { ReactNode } from "react";
import { Clock } from "./Clock";
import { AppleIcon, BlumeyIcon } from "./icons";

/** The menu bar at the top of a Mac's screen. A picture: nothing in it can be used. */
export function MenuBar({ today, isOpen = false }: { today: string; isOpen?: boolean }) {
  return (
    <div className="menu-bar" aria-hidden>
      <AppleIcon />
      <b>Finder</b>
      <span>File</span>
      <span>Edit</span>
      <span>View</span>
      <span className="bead" data-open={isOpen || undefined}>
        <BlumeyIcon />
      </span>
      <Clock today={today} />
    </div>
  );
}

/** A MacBook from the front, with whatever it is given on its screen. */
export function Mac({ children }: { children: ReactNode }) {
  return (
    <div className="mac">
      <div className="lid">
        <div className="screen">{children}</div>
      </div>
      <div className="base" aria-hidden />
    </div>
  );
}
