import { afterEach, expect, test, vi } from "vitest";
import { cleanSeed, dailySeed, dayName, millisecondsToMidnight, pagePath, randomWord } from "./seed";

afterEach(() => vi.useRealTimers());

test("reads a seed the way the app does", () => {
  expect(cleanSeed("ada")).toBe("ada");
  expect(cleanSeed(" Ada ")).toBe(" Ada ");
  expect(cleanSeed("a\nb\u2028c")).toBe("a b c");
  expect(cleanSeed(["first", "second"])).toBe("first");
  expect(cleanSeed(undefined)).toBe("");
  expect(cleanSeed("x".repeat(300))).toHaveLength(200);
  expect(cleanSeed("👩‍👩‍👧".repeat(201))).toBe("👩‍👩‍👧".repeat(200));
});

test("links survive awkward text", () => {
  for (const seed of ["ada", "12/23/2026", "a+b & c", "someone@example.com", "日本語 🌊", "100%"]) {
    expect(new URL(pagePath(seed), "https://blumey.app").searchParams.get("seed")).toBe(seed);
  }
  // A bare plus sign would be read as a space.
  expect(pagePath("a+b")).toBe("/?seed=a%2Bb");
  expect(pagePath("12/23/2026")).toBe("/?seed=12/23/2026");
  expect(pagePath("")).toBe("/");
});

test("daily is the date where you are", () => {
  vi.useFakeTimers({ now: new Date("2026-12-23T03:00:00Z") });
  expect(dailySeed("UTC")).toBe("12/23/2026");
  expect(dailySeed("America/Los_Angeles")).toBe("12/22/2026");
  expect(dailySeed("Pacific/Auckland")).toBe("12/23/2026");
  vi.setSystemTime(new Date("2027-01-05T12:00:00Z"));
  expect(dailySeed("UTC")).toBe("1/5/2027");
  expect(millisecondsToMidnight(new Date(2026, 11, 23, 23, 59, 0))).toBe(60_000);
});

test("names a day", () => {
  expect(dayName("12/23/2026")).toBe("Wed 23");
  expect(dayName("1/5/2027")).toBe("Tue 5");
});

test("shuffle makes words", () => {
  for (let i = 0; i < 200; i++) expect(randomWord()).toMatch(/^[a-z]{4,10}$/);
});
