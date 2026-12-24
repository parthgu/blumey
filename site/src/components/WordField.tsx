"use client";

import { useEffect, useState } from "react";
import type { Blumey } from "@/lib/useBlumey";
import { ShuffleIcon } from "./icons";

/** Type a word, get a wallpaper. */
export function WordField({ blumey }: { blumey: Blumey }) {
  const [isCopied, setCopied] = useState(false);
  useEffect(() => {
    if (!isCopied) return;
    const timer = setTimeout(() => setCopied(false), 1500);
    return () => clearTimeout(timer);
  }, [isCopied]);

  return (
    <div className="field">
      <input
        aria-label="Type a word"
        placeholder="type a word, get a wallpaper"
        value={blumey.seed}
        spellCheck={false}
        autoComplete="off"
        autoCapitalize="none"
        autoCorrect="off"
        enterKeyHint="done"
        onFocus={(event) => event.target.select()}
        onChange={(event) => blumey.type(event.target.value)}
        onBlur={blumey.finishTyping}
        onKeyDown={(event) => event.key === "Enter" && !event.nativeEvent.isComposing && event.currentTarget.blur()}
      />
      {blumey.seed && (
        <button
          className="part px-4"
          onClick={() => navigator.clipboard?.writeText(blumey.link()).then(() => setCopied(true), () => {})}
        >
          {isCopied ? "copied" : "copy link"}
        </button>
      )}
      <button className="part w-11" aria-label="Shuffle" title="shuffle" onClick={blumey.shuffle}>
        <ShuffleIcon />
      </button>
    </div>
  );
}
