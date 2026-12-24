/** Long enough for any phrase, short enough to survive a chat window. As in the app. */
const LONGEST = 200;

/** The seed the app would read from the same link, or "" for Daily. */
export function cleanSeed(raw: string | string[] | null | undefined): string {
  const text = (Array.isArray(raw) ? raw[0] : raw) ?? "";
  const line = text.replace(/[\n-\r\u0085\u2028\u2029]/g, " ");
  if (line.length <= LONGEST) return line;
  // The app counts whole characters, so an emoji is never cut in half.
  return Array.from(new Intl.Segmenter().segment(line), (part) => part.segment)
    .slice(0, LONGEST)
    .join("");
}

/** A slash is fine in a link, and a date reads better with it. */
export const pagePath = (seed: string) => (seed ? `/?seed=${encodeURIComponent(seed).replaceAll("%2F", "/")}` : "/");
export const pageTitle = (seed: string) => (seed ? `${seed} – blumey` : "blumey: a moving wallpaper for your mac");

/** The seed for Daily: the date, such as 12/23/2026, here or in another time zone. */
export function dailySeed(timeZone?: string): string {
  const parts = new Intl.DateTimeFormat("en-u-ca-gregory-nu-latn", {
    timeZone,
    year: "numeric",
    month: "numeric",
    day: "numeric",
  }).formatToParts(new Date());
  const part = (type: string) => parts.find((p) => p.type === type)!.value;
  return `${part("month")}/${part("day")}/${part("year")}`;
}

export function millisecondsToMidnight(now = new Date()): number {
  return new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime() - now.getTime();
}

/** "Wed 23", for a date such as 12/23/2026. */
export function dayName(date: string): string {
  const [month, day, year] = date.split("/").map(Number);
  return `${new Date(Date.UTC(year, month - 1, day)).toLocaleDateString("en", { weekday: "short", timeZone: "UTC" })} ${day}`;
}

const STARTS = "b br c d f fl g h k l m n p r s st t v z".split(" ");
const VOWELS = "a e i o u".split(" ");
const ENDS = ["", "", "l", "m", "n", "r", "s"];

/** A made-up word, short enough to say out loud. The same recipe as the app's Shuffle. */
export function randomWord(): string {
  const pick = (list: string[]) => list[Math.floor(Math.random() * list.length)];
  const syllables = 2 + Math.floor(Math.random() * 2);
  return Array.from({ length: syllables }, () => pick(STARTS) + pick(VOWELS)).join("") + pick(ENDS);
}

/** Letter widths in hundredths of the font size, from the space to the tilde. */
const WIDTHS = [
  27, 30, 49, 64, 65, 99, 65, 31, 37, 37, 52, 67, 30, 46, 30, 37, 65, 41, 62, 63, 66, 60, 63, 57, 63, 63, 30, 32, 67,
  67, 67, 53, 98, 71, 66, 73, 72, 60, 59, 75, 74, 27, 58, 69, 57, 91, 76, 77, 64, 77, 65, 65, 65, 74, 71, 100, 70, 70,
  64, 37, 37, 37, 48, 46, 34, 57, 62, 58, 62, 59, 38, 62, 60, 25, 25, 56, 25, 89, 60, 60, 62, 62, 39, 54, 34, 60, 57,
  83, 56, 58, 56, 44, 35, 44, 67,
];

/**
 * About how wide some large text is, as a multiple of its font size.
 * Worked out from a table, so the server can size the text before any browser
 * has measured it, and nothing jumps when the page wakes up.
 */
export function textWidth(text: string): number {
  let width = 0;
  for (const character of text) {
    const code = character.codePointAt(0)!;
    // Accented letters are like plain ones. Emoji and most Asian scripts are square.
    width += (WIDTHS[code - 32] ?? (code < 0x1100 ? 72 : 102)) / 100 - 0.03;
  }
  return Math.max(0.5, width);
}
