# Livepaper

Animated wallpapers for your Mac. Livepaper plays web pages, shaders, and videos on your desktop, under your icons, and pauses them when you can't see them.

It's free and open source. The gallery lives in this repository: anyone can add a wallpaper with a pull request.

## Features

- **A gallery you browse like a TV home screen.** A large live preview at the top, rows of wallpapers by category below. Point at one to preview it; press Return or double-click to set it.
- **19 wallpapers included.** Space, nature, abstract, retro, and minimal scenes made with WebGL shaders, canvas, and CSS. All MIT licensed.
- **Community gallery.** The Online tab lists every wallpaper in this repo. Downloads come straight from GitHub; there's no server.
- **Bring your own.** Drop in a folder, a zip, an HTML page, a video, a GIF, or a picture, or add any web address.
- **Customize.** Wallpapers can expose settings like colors, speed, and density. Changes show up live.
- **Follows the mouse.** Interactive wallpapers react to the pointer while clicks still reach your desktop.
- **One wallpaper per display**, or the same one on all of them.
- **Saves energy.** Pauses when an app fills the screen, on battery, in Low Power Mode, and while the Mac is locked or asleep.
- **Lock screen.** macOS doesn't let apps animate the lock screen, so Livepaper saves a still frame of your wallpaper as the desktop picture, which macOS shows there. Stopping Livepaper puts your old picture back.
- **Menu bar** controls to pause, shuffle, and stop.

## Requirements

- macOS 26 or later
- Xcode 27.2 or later to build from source

## Build

```sh
git clone https://github.com/onmyway133/livepaper.git
cd livepaper
open Livepaper.xcodeproj
```

Choose the Livepaper scheme and run. The project uses two Swift packages, [SFSafeSymbols](https://github.com/SFSafeSymbols/SFSafeSymbols) and [LaunchAtLogin-Modern](https://github.com/sindresorhus/LaunchAtLogin-Modern), which Xcode fetches on its own. To run it from your own account, set your team under Signing & Capabilities.

From the command line:

```sh
xcodebuild -project Livepaper.xcodeproj -scheme Livepaper -configuration Debug -derivedDataPath build/DerivedData build
```

## How it works

Each display gets a borderless window at the desktop level, behind your icons. Web wallpapers load in a `WKWebView` from a private URL scheme that can only read the wallpaper's own folder. Videos play with `AVPlayerLooper`.

Livepaper pauses a page by holding back its animation frames and pausing its media, so a paused wallpaper uses almost no CPU or GPU.

A wallpaper is a folder with a `LivelyInfo.json` file that names its entry page or video, and an optional `LivelyProperties.json` that lists its settings. See [CONTRIBUTING.md](CONTRIBUTING.md) for the format.

## Project layout

```
Livepaper/            the app
  App/                app entry, menu bar, command line jobs
  Features/           Home (gallery), Customize, Settings, MenuBar
  Library/            models, the desktop engine, services, shared views
Wallpapers/           the gallery: one folder per wallpaper
catalog.json          generated list of the gallery, read by the app
scripts/              catalog builder, thumbnail renderer
```

## Contributing

Wallpapers, bug fixes, and ideas are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## License

The app is licensed under the [GNU Affero General Public License v3.0](LICENSE). Each wallpaper carries its own license in its `LivelyInfo.json`; the ones made for Livepaper are MIT.
