import { useState } from "react";
import { AppleIcon, SendIcon } from "./icons";

/**
 * The one glossy button. A phone can't use a Mac app, so there it passes the page on instead.
 * Both are in the page and globals.css shows the right one, so it never changes in front of you.
 */
export function DownloadButton({ isShort = false }: { isShort?: boolean }) {
  const [isCopied, setCopied] = useState(false);

  /** The phone's own share sheet: AirDrop, Messages, mail. Browsers without one copy the link. */
  function send() {
    const url = location.origin + location.pathname + location.search;
    if (navigator.share) navigator.share({ title: "blumey", url }).catch(() => {});
    else navigator.clipboard?.writeText(url).then(() => setCopied(true), () => {});
  }

  return (
    <>
      <a className="glass on-computer" href="/download">
        {isShort ? "download" : <><AppleIcon />download for mac</>}
      </a>
      <button className="glass on-phone" onClick={send}>
        {isCopied ? "link copied" : isShort ? "send to mac" : <><SendIcon />send to my mac</>}
      </button>
    </>
  );
}
