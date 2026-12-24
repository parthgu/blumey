# Working on blumey

What it should do and look like is in the [product requirements](PRD.md).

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
./scripts/release.sh 1.0           # makes build/release/blumey.dmg, signed and checked by Apple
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
