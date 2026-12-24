"use client";

import { useEffect, useRef, useState } from "react";
import type { Blumey } from "@/lib/useBlumey";
import { Gradient } from "./Gradient";
import { Thumbnail } from "./Thumbnail";

/** A slider's travel, as in the app: the middle is always the seed's own value. */
const SCALES = { speed: [0.25, 1, 3], flow: [0, 1, 2], tone: [-1, 0, 1] } as const;

function valueAt([low, middle, high]: readonly number[], p: number) {
  // The middle has a notch that is easy to land in.
  if (Math.abs(p - 0.5) < 0.025) return middle;
  return p < 0.5 ? low + (middle - low) * p * 2 : middle + (high - middle) * (p - 0.5) * 2;
}

function positionOf([low, middle, high]: readonly number[], v: number) {
  return v < middle ? (v - low) / (middle - low) / 2 : 0.5 + (v - middle) / (high - middle) / 2;
}

const ARROWS: Record<string, number> = { ArrowLeft: -1, ArrowDown: -1, ArrowRight: 1, ArrowUp: 1 };

interface Props {
  blumey: Blumey;
  onSave: () => void;
}

/** The app's panel, control for control. */
export function Panel({ blumey, onSave }: Props) {
  const { shown, tuning, isPaused } = blumey;
  const [isCopied, setCopied] = useState(false);
  /** An empty field means Daily, but the date must not jump in while someone is typing. */
  const [isCleared, setCleared] = useState(false);
  const row = useRef<HTMLDivElement>(null);
  const isDaily = shown === blumey.today;
  const isFavourite = blumey.favourites.includes(shown);
  const isTuned = tuning.speed !== 1 || tuning.flow !== 1 || tuning.tone !== 0;

  useEffect(() => {
    if (!isCopied) return;
    const timer = setTimeout(() => setCopied(false), 1500);
    return () => clearTimeout(timer);
  }, [isCopied]);

  // A new favourite goes to the front, which may have scrolled away. This moves
  // the row and never the page.
  useEffect(() => {
    const picked = row.current?.querySelector("[aria-pressed=true]")?.getBoundingClientRect();
    if (!row.current || !picked) return;
    const { left, right } = row.current.getBoundingClientRect();
    row.current.scrollLeft += Math.min(0, picked.left - left - 4) + Math.max(0, picked.right - right + 4);
  }, [shown, isFavourite]);

  return (
    <div className="app-panel">
      <div className="app-preview">
        <Gradient seed={shown} tuning={tuning} isPaused={isPaused} />
      </div>

      <div className="app-seed">
        <input
          aria-label="Seed"
          placeholder="Type anything"
          value={isCleared && !blumey.seed ? "" : shown}
          spellCheck={false}
          autoComplete="off"
          autoCapitalize="none"
          autoCorrect="off"
          enterKeyHint="done"
          onChange={(event) => {
            setCleared(!event.target.value);
            blumey.type(event.target.value);
          }}
          onKeyDown={(event) => event.key === "Enter" && !event.nativeEvent.isComposing && event.currentTarget.blur()}
          onBlur={() => {
            setCleared(false);
            blumey.finishTyping();
          }}
        />
        <button
          aria-label={isFavourite ? "Remove from Favourites" : "Add to Favourites"}
          aria-pressed={isFavourite}
          onClick={() => blumey.toggleFavourite(shown)}
        >
          <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden fill={isFavourite ? "currentColor" : "none"}>
            <path d="m9 1.9 2.2 4.6 5 .7-3.6 3.5.9 5L9 13.3l-4.5 2.4.9-5L1.8 7.2l5-.7z" stroke="currentColor" strokeWidth="1.4" strokeLinejoin="round" />
          </svg>
        </button>
      </div>

      <div>
        <div className="app-picker">
          <button aria-pressed={isDaily} onClick={() => blumey.show("")}>Daily</button>
          <button aria-pressed={!isDaily} onClick={blumey.showCustom}>Custom</button>
        </div>
        <p className="app-caption mt-1.5">
          {isDaily ? "Today’s date. It changes at midnight." : "Any text works. Same text, same colours."}
        </p>
      </div>

      <div className="app-row">
        <button className="app-button" disabled={!blumey.canGoBack} onClick={blumey.goBack}>Previous</button>
        <button className="app-button" onClick={blumey.shuffle}>Shuffle</button>
      </div>

      <hr />
      <div className="app-favourites" ref={row}>
        {blumey.favourites.length === 0 && <p className="app-caption m-auto">No favourites yet. The star keeps one.</p>}
        {blumey.favourites.map((seed) => (
          <button key={seed} aria-pressed={seed === shown} onClick={() => blumey.show(seed)}>
            <Thumbnail seed={seed} tone={Math.round(tuning.tone * 10) / 10} />
            <span>{seed}</span>
          </button>
        ))}
      </div>
      <hr />

      <div className="app-sliders">
        {(["speed", "flow", "tone"] as const).map((name) => (
          <label key={name}>
            <span className="capitalize">{name}</span>
            <input
              type="range"
              min={0}
              max={1}
              step={0.005}
              value={positionOf(SCALES[name], tuning[name])}
              onChange={(event) => blumey.tune({ [name]: valueAt(SCALES[name], Number(event.target.value)) })}
              onKeyDown={(event) => {
                // One press has to be enough to leave the notch in the middle.
                const way = ARROWS[event.key];
                if (!way || event.metaKey || event.ctrlKey || event.altKey) return;
                event.preventDefault();
                const next = positionOf(SCALES[name], tuning[name]) + way * 0.05;
                blumey.tune({ [name]: valueAt(SCALES[name], Math.min(1, Math.max(0, next))) });
              }}
            />
          </label>
        ))}
      </div>

      <div className="app-row">
        <button
          className="app-button"
          onClick={() => navigator.clipboard?.writeText(blumey.link(shown)).then(() => setCopied(true), () => {})}
        >
          {isCopied ? "Copied" : "Copy Link"}
        </button>
        <button className="app-button" onClick={onSave}>Save Image…</button>
        <button className="app-button" onClick={() => blumey.setPaused(!isPaused)}>{isPaused ? "Resume" : "Pause"}</button>
      </div>

      <div className="app-footer">
        <span className="app-caption mr-auto">{isPaused ? "Paused" : "Moving"}</span>
        {isTuned && <button onClick={blumey.resetTuning}>Reset</button>}
      </div>
    </div>
  );
}
