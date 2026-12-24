"use client";

import { useEffect, useState } from "react";
import { dayName } from "@/lib/seed";

/** The date and time as a menu bar has them. The time appears once the browser has it. */
export function Clock({ today }: { today: string }) {
  const [time, setTime] = useState("");
  useEffect(() => {
    const tick = () => setTime(new Date().toLocaleTimeString("en", { hour: "numeric", minute: "2-digit" }).replace(/\s?[AP]M/, ""));
    tick();
    const timer = setInterval(tick, 5000);
    return () => clearInterval(timer);
  }, []);
  return (
    <span className="whitespace-nowrap tabular-nums">
      {dayName(today)}&ensp;{time}
    </span>
  );
}
