# Blumey

A Mac menu bar app that draws a flowing gradient wallpaper from a seed. Read [docs/PRD.md](docs/PRD.md) before changing behaviour or design.

- `.local/` holds private notes and third-party reference images. It is ignored by git. Never commit, quote or link its contents.
- Colours must match the graditar npm package for the same seed. `Tests/Fixtures/graditar-v1.json` is generated from graditar 0.1.1. Do not edit it by hand to make a test pass.
- Everything must build and test from the command line, not only inside Xcode.
- macOS 14 is the minimum. Guard newer APIs.
- Judge visual changes by looking at rendered frames, not by reading shader code.
- Work on a branch and open a pull request. Do not merge without the owner's approval.
