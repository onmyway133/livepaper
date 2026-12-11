# Building and how it works

## Build it

You need macOS 26 or later and Xcode 27.2 or later.

```sh
git clone https://github.com/onmyway133/livepaper.git
cd livepaper
open Livepaper.xcodeproj
```

Pick the **Livepaper** scheme and press Run. Xcode fetches the packages it uses: [SFSafeSymbols](https://github.com/SFSafeSymbols/SFSafeSymbols), [LaunchAtLogin-Modern](https://github.com/sindresorhus/LaunchAtLogin-Modern), and [Sparkle](https://github.com/sparkle-project/Sparkle) for updates. To sign it as yourself, set your team under **Signing & Capabilities**.

From the terminal:

```sh
xcodebuild -project Livepaper.xcodeproj -scheme Livepaper -configuration Debug \
    -derivedDataPath build/DerivedData build
open build/DerivedData/Build/Products/Debug/Livepaper.app
```

The project uses folders, not groups: add a Swift file on disk and Xcode picks it up.

## How it works

**On the desktop.** Each display gets a borderless window at the desktop level, behind your icons, on every Space. It ignores the mouse, so clicks reach the desktop. Livepaper watches the pointer and passes its position to wallpapers that want it.

**Web wallpapers** load in a `WKWebView` through a private URL scheme that can only read files inside the wallpaper's own folder. A small script added to every page lets Livepaper pause it, send it settings, and send it mouse movement.

**Videos** play with `AVPlayerLooper`.

**Pausing.** Every couple of seconds Livepaper checks whether a window covers each display, whether the Mac is on battery or in Low Power Mode, and whether it's locked or asleep. A paused page has its animation frames held back, its CSS animations frozen, and its media paused, so it uses almost nothing.

**The lock screen.** A few seconds after a wallpaper starts, Livepaper saves a still frame and sets it as the desktop picture, which macOS shows on the lock screen. It remembers your original picture and puts it back when you stop.

**Updates.** Sparkle checks `appcast.xml` in this repository. Each release is signed, and the app checks the signature against the public key in `Config/Info.plist` before installing.

**The online gallery.** The **Online** tab reads `catalog.json` from this repository on GitHub, and downloads files straight from it. A GitHub Action checks each pull request and rebuilds `catalog.json` after a merge, so there's no server to run.

## Where things are

```
Livepaper/
  App/            app entry, scenes, command line jobs
  Features/
    Home/         the gallery: hero, shelves, cards, top bar
    Customize/    the settings sheet for a wallpaper
    Settings/     the app's Settings window
    MenuBar/      the menu bar menu and app menus
  Library/
    Models/       wallpaper, LivelyInfo.json, and settings parsing
    Engine/       desktop windows, renderers, pausing
    Services/     library, catalog, import, thumbnails, lock screen
    Views/        shared views
Wallpapers/       the gallery, one folder per wallpaper
catalog.json      generated list of the gallery
scripts/          catalog builder, thumbnail renderer
docs/             these pages
```

## Handy modes

Livepaper has a few modes for development, set with environment variables:

| Variable | Does |
|---|---|
| `LIVEPAPER_RENDER_THUMBNAILS=<folder>` | Renders a `thumbnail.jpg` for each wallpaper in the folder that has none, then quits. Add `LIVEPAPER_FORCE=1` to redo them all, or `LIVEPAPER_ONLY=<id>` for one. |
| `LIVEPAPER_SNAPSHOT_DIR=<folder>` | Saves PNGs of the gallery, Customize, and Settings, then quits. `LIVEPAPER_FOCUS=<id>` picks the wallpaper in the hero (also on a normal launch, for window screenshots), and `LIVEPAPER_SNAPSHOT_PLAYING=<id>` shows it as playing without touching the desktop. |
| `LIVEPAPER_DEMO=<seconds>` | Runs normally, but the gallery steps through the wallpapers by itself. Handy for recording. `LIVEPAPER_DEMO_ONLY=<prefix>` limits it to ids with that prefix, such as `lofi-`. |

## Code style

Swift 6 with strict concurrency and `@Observable` models. SwiftUI with Liquid Glass buttons and grouped forms. SF Symbols through SFSafeSymbols. Follow the code around you, and keep views small.
