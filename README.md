# Blumey

A living gradient wallpaper for Mac, grown from a word.

Type a word and your desktop becomes a slowly flowing gradient. The same word always gives the same colours. Colours come from [graditar](https://graditar.dev).

**[Download for Mac](https://github.com/parthgu/blumey/releases/latest)**. Free, for macOS 14 or later on Apple silicon.

- [Product requirements](docs/PRD.md)

## Build

Needs macOS 14 or later and a recent Xcode (developed with Xcode 27.3). There are no other dependencies.

```sh
swift test                 # all tests
./scripts/build-app.sh     # makes build/Blumey.app
open build/Blumey.app
```

Draw one frame to a file:

```sh
swift run blumey-render blumey out.png --time 1000 --size 1600x900
```

Blumey runs from the menu bar and draws behind your desktop icons. Click its icon for the panel: seeds, favourites, sliders, sharing and settings. It stands still while the desktop is covered, the screen is locked or asleep, in Low Power Mode, and on battery unless you turn that off in Settings. Quit it to get your own wallpaper back.

The screensaver shows the same picture as the wallpaper, still moving, with the seed in a corner. Install it from Settings in the panel, then choose it in System Settings: Wallpaper, Screen Saver…, Other, Show All, Blumey. macOS only starts it if the display is set to stay on for longer than the screensaver's delay.

No icon in the menu bar? If the menu bar is full, macOS hides icons behind the notch. Open Blumey again and the panel appears in the top right corner.

A link such as `blumey://open?seed=ada` shows that seed in the app.

The lock screen shows your normal system wallpaper, not Blumey. "Show on Lock Screen" keeps a still frame there and changes it with the seed. It stands still because macOS has no public way for an app to animate the lock screen. Turn it off to get your old wallpaper back: Blumey keeps a copy, in case the original file goes missing.

Print frame rate, CPU and GPU use while the app runs:

```sh
BLUMEY_STATS=1 build/Blumey.app/Contents/MacOS/Blumey
```

The icon is a small scene in code, holding a real gradient from the seed `pinstripe`. Draw it again after changing it:

```sh
./scripts/draw-icon.sh     # the layers in Design/Blumey.icon, and PNGs for the website
```

## Release

```sh
./scripts/release.sh 1.0           # makes build/release/Blumey.dmg, signed and checked by Apple
./scripts/release.sh --test 1.0    # a trial run that needs no Apple account
```

It works from the main branch as it is on GitHub, runs the tests first, and publishes nothing. It ends with the command that does.

Set up once, with a paid [Apple Developer Program](https://developer.apple.com/programs/) membership:

1. In Xcode, open Settings, Accounts, Manage Certificates, and add a Developer ID Application certificate. If Xcode says only the Account Holder can, make it on [Apple's website](https://developer.apple.com/account/resources/certificates/add) instead.
2. Make an app-specific password at [account.apple.com](https://account.apple.com), under Sign-In and Security.
3. Keep it in the keychain, where the script looks for it. This asks for the password:

   ```sh
   xcrun notarytool store-credentials blumey --apple-id YOUR_APPLE_ACCOUNT --team-id YOUR_TEAM_ID
   ```

## Folders

| Folder | What it holds |
| --- | --- |
| `Sources/GraditarKit` | The graditar port: a seed becomes colours |
| `Sources/GradientRenderer` | Colour ordering, motion, the GPU code and an AppKit view |
| `Sources/BlumeyApp` | The menu bar app: the panel, wallpaper windows and pausing |
| `Sources/BlumeySaver` | The screensaver |
| `Sources/BlumeyShared` | What the app tells the screensaver, and the daily seed |
| `Sources/blumey-render` | The command-line renderer |
| `Sources/blumey-icon` | Draws the app icon's layers |
| `scripts` | Building the app, making a release, drawing the icon |
| `Design` | The icon: `Blumey.icon` for the app, and PNGs |
| `site` | The blumey.app page: `pnpm install`, then `pnpm dev` in that folder |

## License

MIT
