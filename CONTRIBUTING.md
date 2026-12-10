# Contributing to Livepaper

Thanks for helping. The easiest way to contribute is to add a wallpaper. Code changes are welcome too: open an issue first for anything large so we can agree on the approach.

## Submit a wallpaper

1. Fork this repository.
2. Add a folder under `Wallpapers/`. Name it in lowercase with dashes, like `Wallpapers/ocean-dusk/`.
3. Put these files in it:

   | File | Required | What it is |
   |---|---|---|
   | `index.html` (or a video, GIF, or picture) | yes | The wallpaper itself |
   | `LivelyInfo.json` | yes | Title, description, author, license, and type |
   | `thumbnail.jpg` | yes | 960×540 JPEG, under 400 KB, showing how it really looks |
   | `LivelyProperties.json` | no | Settings people can change, like colors and speed |
   | anything else | no | Scripts, images, fonts, and shaders the page uses |

4. Check it: `node scripts/build-catalog.mjs --validate`
5. Open a pull request. A check runs on it automatically. Once it's merged, the wallpaper shows up in everyone's Online tab. Don't edit `catalog.json`; it's rebuilt after each merge.

### Rules

- **License.** You made it, or its license allows anyone to share and change it. Accepted: `MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC`, `CC0-1.0`, `CC-BY-4.0`, `CC-BY-SA-4.0`, `Unlicense`. Code or art taken from somewhere else needs its source and license in the description. Stock footage sites usually forbid redistributing their clips as wallpapers, so please don't submit them.
- **Everything in the folder.** No scripts, styles, fonts, or images from other servers. Wallpapers have to work offline, and we don't want them calling home. Copy any library you use into the folder.
- **Size.** Under 25 MB for the whole folder and 20 MB for any one file. Videos should be H.264 or HEVC `.mp4` and loop cleanly.
- **Gentle on the Mac.** It runs all day. Keep the frame rate reasonable, offer a quality setting for heavy shaders, and don't animate when nothing changes.
- **No programs.** Only web pages, videos, GIFs, and pictures. No `.app`, scripts, or binaries.
- **Suitable for work.** Nothing violent, sexual, or hateful. No logos or characters you don't own.

### LivelyInfo.json

```json
{
  "Title": "Ocean Dusk",
  "Desc": "Layers of sea roll toward you under a low sun.",
  "Author": "Your Name",
  "License": "MIT",
  "Contact": "https://github.com/your-name",
  "Type": 1,
  "FileName": "index.html",
  "Thumbnail": "thumbnail.jpg",
  "Category": "Nature",
  "Tags": ["nature", "ocean", "interactive"],
  "Version": 1
}
```

- `Type`: `1` web page, `2` web page that reacts to audio, `7` video, `8` GIF, `11` picture.
- `Category`: `Space`, `Nature`, `Abstract`, `Retro`, `Minimal`, `Video`, or `Other`.
- `Tags`: add `interactive` if it reacts to the mouse.
- `Source` (optional): a link to where the original came from, if it's adapted.
- Keys aren't case sensitive.

### LivelyProperties.json

Each key is a setting. Livepaper shows them in the Customize sheet and sends the saved value to your page when it loads, and again whenever it changes:

```json
{
  "colorA": { "type": "color", "text": "Glow", "value": "#FFD86B" },
  "count": { "type": "slider", "text": "Fireflies", "value": 90, "min": 20, "max": 250, "step": 5 },
  "night": { "type": "checkbox", "text": "Night", "value": true },
  "sky": { "type": "dropdown", "text": "Sky", "value": 0, "items": ["Dusk", "Forest", "Plum"] },
  "labelLook": { "type": "label", "value": "Look" }
}
```

Types: `slider`, `checkbox`, `color` (hex), `dropdown` (sends the index), `textbox`, `button` (sends `true`), and `label` (starts a new section). Add `"help"` to a slider for a short hint.

In your page, listen for the values:

```js
function livelyPropertyListener(name, value) {
  if (name === 'count') settings.count = value;
}
```

Livepaper also calls `livelyWallpaperPlaybackChanged(json)` with `{"IsPaused": true}` when it pauses. You don't have to handle it: animation frames, CSS animations, and media pause on their own.

### Thumbnails

With Xcode installed, render one with the app's own renderer:

```sh
scripts/render-thumbnails.sh your-folder-name
```

Otherwise, take a screenshot of the page in a browser at 1920×1080 and save it as a 960×540 JPEG.

### Test it

In Livepaper, choose **+ › Import Files…** and pick your folder, or drag the folder onto the gallery. Leave it running a while, and check that the Mac stays cool and that the page looks right on both a small and a wide display.

## Ideas for wallpapers

Looking for something to make? Any of these would be welcome.

**WebGL shaders**
- Raymarched scenes: floating islands, an endless canyon, a glass sphere in a room, a slow orbit around a planet with rings.
- Fluid dynamics: ink in water, smoke following the mouse, a lava field.
- Domain-warped noise (fbm of fbm) for marble, gas giants, and oil on water.
- Reaction-diffusion (Gray-Scott) growing coral and fingerprint patterns.
- Voronoi cells for stained glass, cracked earth, or a slowly shifting mosaic.
- Caustics on a pool floor, or sunlight through leaves.
- A day-night sky driven by the real clock: sunrise, golden hour, stars.

**Canvas 2D**
- Boids: a flock of birds or a school of fish that avoids the pointer.
- Spring physics: hanging lanterns, wind chimes, a curtain of beads.
- L-system trees that grow, bloom, and drop leaves with the seasons.
- A pendulum wave or harmonograph tracing slow curves.
- Rain on a window with drops that merge and slide down.
- A cozy pixel-art room with a window whose view follows the time of day.

**CSS only**
- Layered parallax landscapes with `transform: translateZ()` and `perspective`.
- Morphing blobs from animated `border-radius`, blurred and blended with `mix-blend-mode`.
- Conic gradient pinwheels and aurora washes with `@property`-animated angles and colors.
- SVG `feTurbulence` + `feDisplacementMap` for water ripples and heat haze.
- Scroll-free typographic clocks and calendars using `font-variation-settings` to breathe.
- Fake 3D cubes and orbits with `transform-style: preserve-3d`.

**Data you can see**
- A world map with the live day-night line.
- A calm weather scene from the current hour (no network: use the clock and season).
- The phase of the moon tonight.

## Code contributions

- Build with Xcode 27.2 or later. The project uses folders, not groups: add a Swift file on disk and Xcode picks it up.
- Follow the code around you: Swift 6, SwiftUI, `@Observable` models, SF Symbols through SFSafeSymbols.
- UI uses Liquid Glass buttons and grouped forms. Keep new screens consistent with the gallery and Settings.
- Keep pull requests small and focused, with a clear description of what changed and why.

By contributing code, you agree it's licensed under the AGPL-3.0, like the rest of the app.
