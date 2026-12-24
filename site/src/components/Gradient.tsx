"use client";

import { useEffect, useRef, useState, type CSSProperties, type RefObject } from "react";
import { MIDDLE, type Tuning } from "@/gradient/flow";
import { GRAIN_SIDE, grainTile } from "@/gradient/grain";
import { roughly } from "@/gradient/tint";
import { GradientView } from "@/gradient/view";

interface Props {
  seed: string;
  tuning?: Tuning;
  isPaused?: boolean;
  hasGrain?: boolean;
  /** A small frame to start from. Without one, the seed's colours stand in. */
  still?: string;
  /** For reading the picture back. */
  view?: RefObject<GradientView | null>;
}

/** A moving gradient that fills whatever it is put in. It only works while it is near the window. */
export function Gradient({ seed, tuning = MIDDLE, isPaused = false, hasGrain = false, still, view }: Props) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const own = useRef<GradientView>(null);
  const latest = useRef({ seed, tuning, isPaused });
  const [isReady, setReady] = useState(false);
  const [grain, setGrain] = useState<CSSProperties>();

  useEffect(() => {
    latest.current = { seed, tuning, isPaused };
    own.current?.setSeed(seed);
    own.current?.setTuning(tuning);
    own.current?.setPaused(isPaused);
  }, [seed, tuning, isPaused]);

  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => {
        const isNear = entries.at(-1)!.isIntersecting;
        if (!own.current && isNear) {
          const { seed, tuning, isPaused } = latest.current;
          own.current = new GradientView(canvas.current!, seed, isPaused, () => setReady(true));
          own.current.setTuning(tuning);
          if (view) view.current = own.current;
        }
        own.current?.setOnScreen(isNear);
      },
      { rootMargin: "200px" },
    );
    observer.observe(canvas.current!);
    return () => {
      observer.disconnect();
      own.current?.destroy();
      own.current = null;
    };
  }, [view]);

  useEffect(() => {
    if (!hasGrain) return;
    const side = GRAIN_SIDE / Math.max(1, Math.round(devicePixelRatio));
    setGrain({ backgroundImage: `url(${grainTile()})`, backgroundSize: side });
  }, [hasGrain]);

  return (
    <div className="gradient" aria-hidden style={{ backgroundImage: still ? `url(${still})` : roughly(seed) }}>
      <canvas ref={canvas} data-ready={isReady || undefined} />
      {grain && <div style={grain} />}
    </div>
  );
}
