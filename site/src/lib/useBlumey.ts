import { useCallback, useEffect, useRef, useState } from "react";
import { MIDDLE, type Tuning } from "@/gradient/flow";
import { cleanSeed, dailySeed, millisecondsToMidnight, pagePath, pageTitle, randomWord } from "@/lib/seed";

/** The app's own state: the seed, what was there before, favourites and the sliders. */
export function useBlumey(firstSeed: string, firstToday: string) {
  /** Empty means Daily. */
  const [seed, setSeed] = useState(firstSeed);
  const [today, setToday] = useState(firstToday);
  const [history, setHistory] = useState<string[]>([]);
  const [favourites, setFavourites] = useState(["grace", "mint", "tide", "borrow"]);
  const [tuning, setTuning] = useState<Tuning>(MIDDLE);
  const [isPaused, setPaused] = useState(false);
  const isTyping = useRef(false);
  const lastCustom = useRef(firstSeed || "blumey");

  useEffect(() => setPaused(matchMedia("(prefers-reduced-motion: reduce)").matches), []);

  // Daily changes at midnight, also after a night asleep.
  useEffect(() => {
    const refresh = () => setToday(dailySeed());
    refresh();
    const timer = setTimeout(refresh, millisecondsToMidnight() + 500);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      clearTimeout(timer);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [today]);

  const address = pagePath(seed);
  useEffect(() => {
    if (seed) lastCustom.current = seed;
    const timer = setTimeout(() => {
      if (location.pathname + location.search !== address) window.history.replaceState(null, "", address);
      document.title = pageTitle(seed);
    }, 300);
    return () => clearTimeout(timer);
  }, [seed, address]);

  const current = useRef(firstSeed);
  const change = useCallback((next: string, typed: boolean) => {
    const before = current.current;
    if (next === before) return;
    // A whole word counts as one step back.
    if (!(typed && isTyping.current)) setHistory((all) => [...all, before].slice(-50));
    isTyping.current = typed;
    current.current = next;
    setSeed(next);
  }, []);

  const shown = seed || today;
  return {
    seed,
    today,
    /** What the wallpaper is made from. */
    shown,
    tuning,
    isPaused,
    setPaused,
    favourites,
    canGoBack: history.length > 0,
    link: (one = seed) => location.origin + pagePath(one),
    show: (next: string) => change(next, false),
    type: (text: string) => change(cleanSeed(text), true),
    finishTyping: () => void (isTyping.current = false),
    showCustom: () => seed || change(lastCustom.current, false),
    shuffle: () => change(randomWord(), false),
    goBack() {
      isTyping.current = false;
      current.current = history.at(-1) ?? seed;
      setSeed(current.current);
      setHistory(history.slice(0, -1));
    },
    toggleFavourite: (one: string) =>
      setFavourites((all) => (all.includes(one) ? all.filter((other) => other !== one) : [one, ...all])),
    tune(change: Partial<Tuning>) {
      setTuning((old) => {
        const next = { ...old, ...change };
        // Keep the picture where it is when the speed changes.
        return { ...next, offset: old.offset + (Date.now() / 1000) * (old.speed - next.speed) };
      });
    },
    resetTuning: () => setTuning(MIDDLE),
  };
}

export type Blumey = ReturnType<typeof useBlumey>;
