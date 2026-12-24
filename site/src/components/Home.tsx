"use client";

import { useRef, type CSSProperties } from "react";
import type { GradientView } from "@/gradient/view";
import { saveImage } from "@/lib/saveImage";
import { textWidth } from "@/lib/seed";
import { useBlumey } from "@/lib/useBlumey";
import type { Visitor } from "@/lib/visitor";
import { DownloadButton } from "./DownloadButton";
import { Gradient } from "./Gradient";
import { Mac, MenuBar } from "./Mac";
import { Panel } from "./Panel";
import { Price } from "./Price";
import { Thumbnail } from "./Thumbnail";
import { TopBar } from "./TopBar";
import { WordField } from "./WordField";

const PRINTS = ["grace", "mint", "tide", "borrow", "sunday", "hello"];

const QUESTIONS = [
  ["is it really free?", "yes. the code is on github, so you can also read it, change it or build it yourself."],
  ["which macs does it run on?", "any with apple silicon, so m1 or newer, on macos 14 or later."],
  ["will it slow my mac down?", "it stops drawing whenever you can’t see it: behind your windows, when the screen is locked, and in low power mode."],
  ["can i use my own photos?", "no. every picture is grown from a word."],
];

export function Home({ firstSeed, firstToday, still }: Visitor) {
  const blumey = useBlumey(firstSeed, firstToday);
  const { shown, today, tuning, isPaused } = blumey;
  const inMenuBar = useRef<GradientView>(null);
  const motion = { tuning, isPaused, hasGrain: true };

  return (
    <>
      <TopBar />

      <main id="top">
        <header className="hero">
          <h1 className="name">blumey</h1>
          <p className="lead mb-8">a moving wallpaper for your mac</p>
          <DownloadButton />
          <p className="small mt-3">free and open source. macos 14 or later</p>

          <div className="hero-mac">
            <Mac>
              <Gradient seed={shown} {...motion} still={still} />
              <MenuBar today={today} />
            </Mac>
            <p className="seed" style={{ "--line": textWidth(shown) } as CSSProperties}>{shown}</p>
          </div>

          <ul className="prints" aria-label="Some words to try">
            {PRINTS.map((word) => (
              <li key={word}>
                <button className="print" aria-pressed={word === shown} onClick={() => blumey.show(word)}>
                  <Thumbnail seed={word} width={240} height={150} />
                  <span>{word}</span>
                </button>
              </li>
            ))}
          </ul>
        </header>

        <section className="feature">
          <div>
            <h2>it lives in the menu bar</h2>
            <p>speed, flow and tone, one click away. this panel works. go on, move a slider.</p>
          </div>
          <div className="scene">
            <Gradient seed={shown} {...motion} view={inMenuBar} />
            <MenuBar today={today} isOpen />
            <div className="popover">
              <Panel blumey={blumey} onSave={() => saveImage(inMenuBar.current, shown)} />
            </div>
          </div>
        </section>

        <section id="turn" className="turn">
          <div className="turn-mac">
            <Mac>
              <Gradient seed={shown} {...motion} />
              <MenuBar today={today} />
            </Mac>
          </div>
          <h2 className="title">your turn</h2>
          <WordField blumey={blumey} />
        </section>

        <Price>
          <Gradient seed={shown} {...motion} />
        </Price>

        <section id="questions" className="questions">
          <h2 className="title">questions</h2>
          {QUESTIONS.map(([question, answer]) => (
            <details key={question} name="questions">
              <summary>{question}</summary>
              <p>{answer}</p>
            </details>
          ))}
        </section>
      </main>

      <footer>
        <span>© 2026 blumey</span>
        <a href="https://graditar.dev">colours by graditar</a>
      </footer>
    </>
  );
}
