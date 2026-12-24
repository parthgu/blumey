# Blumey: product requirements

Blumey is a free Mac menu bar app that turns the desktop into a slowly flowing gradient, generated from a [graditar](https://github.com/parthgu/graditar) seed. The same seed always gives the same colours, so a wallpaper can be shared as a single word, and today's date gives everyone the same gradient of the day.

Version 1 ships the live wallpaper, a matching screensaver and a small menu bar panel.

## Decided

- Name: Blumey. Domain: blumey.app.
- Free, with a public repo and the MIT license.
- macOS 14 or later.
- Daily is the default mode.
- SwiftUI for the panel and settings, AppKit for wallpaper windows, Metal for the gradient.

## Goals

- Large soft fields of colour that flow slowly. Never static, never distracting.
- Every look comes from a seed, and matches graditar for that seed.
- Light on the machine, and paused when it can't be seen.

## Not in version 1

- Photo, video or web-page wallpapers. Every frame is generated.
- iPhone, iPad or lock screen versions.
- Accounts, sync or a paid tier.
- A full gradient editor. Fine-tuning stays on graditar.dev.

## The gradient

- **Few, large fields of colour.** Each covers a big part of the screen. No small blobs.
- **Liquid motion.** Fields stretch, fold and drift like ink in water. Over 30 seconds the layout changes completely, but no single point moves quickly.
- **Varied edges.** Some boundaries are wide and smoky, others are tight folds. Uniform blur everywhere looks lifeless.
- **Tonal depth.** A colour appears in lighter and darker shades, so large areas are never flat.
- **Vivid.** High saturation, clean blends, no muddy grey where colours meet, no white glare.
- **Fine grain.** Barely visible, and enough to hide banding on a 5K display.

Graditar resolves a seed into eight traits. Blumey keeps them and adds two:

| Trait | In the wallpaper |
| --- | --- |
| hue, harmony | The palette, same as graditar |
| tone | Pale to vivid |
| spots | Size of the colour fields: more spots, slightly smaller fields, always large |
| spread, layout | Where fields start before they flow |
| softness | Width of the blend between fields |
| highlight | Off by default |
| speed (new) | How fast the field flows, default slow |
| flow (new) | How much fields stretch and fold |

## Seeds and modes

| Mode | Seed | Version |
| --- | --- | --- |
| Daily (default) | The local date as month/day/year, such as `12/23/2026` or `1/5/2027` | 1 |
| Custom | Any text the user types | 1 |
| Time of day | Current seed, shifted in tone by the clock | Later |
| Now playing | Track title and artist | Later |

- **Same seed, same palette.** The Swift port must match graditar for a given `ALGORITHM_VERSION`. `Tests/Fixtures/graditar-v1.json` holds expected results from the npm package.
- **The date is a seed like any other.** Typing `12/23/2026` gives the same picture as Daily on that day. File names use dashes instead of slashes.
- **Motion is seeded too.** Time comes from the wall clock, so two Macs on one seed show the same picture at the same moment.
- **Shareable.** "Copy link" gives a web link for the seed, `https://blumey.app/?seed=ada`, and `blumey://open?seed=ada` opens in the app.

## Features

**Live wallpaper**

- Fills every display, behind the desktop icons and under all windows, on all Spaces.
- Pauses when fully covered, when the screen is locked or asleep, and in Low Power Mode. Pausing on battery is a setting, on by default.
- When paused, the last frame stays on screen.
- "Show on Lock Screen" keeps a rendered frame as the normal system wallpaper and updates it with the seed. Off by default. Turning it off puts the old wallpaper back.

**Menu bar panel**

- Live preview, current seed and mode picker.
- A seed field that changes the wallpaper as you type.
- Shuffle, Previous and Favourites.
- Sliders for speed, flow and tone. The middle is always the seed's own value. Tone moves graditar's tone trait, so the colours stay ones graditar can make.
- Copy link, Save as image and Pause.
- Opening Blumey again shows the panel in the top right corner, because a full menu bar can hide the icon behind the notch.

**Screensaver**

- The same renderer, with the seed shown small in a corner.
- Shows the same picture as the wallpaper at the same moment, so one flows into the other. The app leaves its seed and settings in a file that the screensaver reads.
- Comes inside the app. Settings installs it, and a new version of the app updates it.

**Settings**

- Launch at login, per-display seeds, battery behaviour, frame rate cap and grain.

## Personality and interface

Blumey should feel like a well-made utility from the early Mac OS X years: tactile, a little nostalgic and dryly funny. It is never cute: no mascot, no smiling blobs, no pet names for features.

- **The gradient is the only colour.** Everything else is grey, black or white.
- **Controls feel physical.** A soft gloss, a visible press, dials and sliders that look like parts.
- **Glossy, not busy.** One glossy element per view. The rest stays flat.
- **Plain type.** One clean sans serif, large and tight for headlines, small grey captions like file names.
- **Dry, short copy.** Features keep plain names: Daily, Shuffle, Favourites.
- **The icon is an object.** A bead of glass set in a grey plate, with a gradient flowing inside.

## Performance targets

On an M1 MacBook Air with a 5K display at 60 fps. The gradient is soft, so it can render well below full resolution and be scaled up, with grain added at full resolution.

| Measure | Target |
| --- | --- |
| CPU while animating | under 3% |
| GPU while animating | under 10% |
| Memory | under 80 MB |
| CPU while paused | about 0% |

## Milestones

1. **The gradient, in a plain window.** Approved by eye before anything else is built.
2. **GraditarKit complete.** Every fixture passes.
3. **Wallpaper.** Desktop-level windows, pause rules, still fallback, performance targets met.
4. **Menu bar panel.** Daily and Custom modes, favourites, sliders, sharing.
5. **Release.** Screensaver, signing, notarization, updates, Homebrew cask, blumey.app.

## Known risks

- There is no public system-wide API for the current track, so Now playing is out of version 1.
- The macOS screensaver framework is old and unreliable on recent versions, so it ships last.
- Desktop-level windows can behave oddly with Stage Manager, desktop widgets and full-screen Spaces. Test early.
