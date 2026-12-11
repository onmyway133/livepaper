# Making a wallpaper

A Livepaper wallpaper is a folder. Inside it is the wallpaper itself (usually an `index.html`), a file that describes it, and a thumbnail. That's all.

```
Wallpapers/ocean-dusk/
  index.html               the wallpaper
  LivelyInfo.json          its name, author, license, and type
  thumbnail.jpg            960×540, how it looks
  LivelyProperties.json    optional: settings people can change
  ...                      any scripts, images, fonts, or shaders it uses
```

The easiest start is to copy a folder from `Wallpapers/` and change it.

## The wallpaper

A **web page** is the most flexible: canvas, WebGL, CSS animation, SVG, anything Safari can show. It fills the screen, so size it to the window (`100vw` × `100vh`) and handle `resize`.

**Videos** (`.mp4`, H.264 or HEVC), **GIFs**, and **pictures** work too. Make videos loop cleanly.

Livepaper pauses your page when nobody can see it: it holds back `requestAnimationFrame`, freezes CSS animations, and pauses `<video>` and `<audio>`. If you use `requestAnimationFrame`, you get pausing for free.

## LivelyInfo.json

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

| Key | What to put |
|---|---|
| `Title` | Up to 40 characters |
| `Desc` | One or two sentences about what it shows |
| `Author` | Your name |
| `License` | `MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC`, `CC0-1.0`, `CC-BY-4.0`, `CC-BY-SA-4.0`, or `Unlicense` |
| `Type` | `1` web page, `2` web page that reacts to audio, `7` video, `8` GIF, `11` picture |
| `FileName` | The file to open, inside the folder |
| `Thumbnail` | Usually `thumbnail.jpg` |
| `Category` | `Space`, `Nature`, `Abstract`, `Retro`, `Minimal`, `Video`, or `Other` |
| `Tags` | Words people might search for. Add `interactive` if it follows the mouse |
| `Source` | Optional: a link to the original, if you adapted someone's work |

Keys aren't case sensitive.

## Settings people can change

Add `LivelyProperties.json` to let people tweak your wallpaper in **Customize**. Each key is one setting:

```json
{
  "labelLook": { "type": "label", "value": "Look" },
  "glow": { "type": "color", "text": "Glow", "value": "#FFD86B" },
  "count": { "type": "slider", "text": "Fireflies", "value": 90, "min": 20, "max": 250, "step": 5 },
  "night": { "type": "checkbox", "text": "Night", "value": true },
  "sky": { "type": "dropdown", "text": "Sky", "value": 0, "items": ["Dusk", "Forest", "Plum"] }
}
```

| Type | Sends |
|---|---|
| `slider` | a number. Add `"help"` for a short hint under it |
| `checkbox` | `true` or `false` |
| `color` | a hex string like `"#FFD86B"` |
| `dropdown` | the index of the chosen item |
| `textbox` | a string |
| `button` | `true` when pressed |
| `label` | nothing: it starts a new section |

## Talking to Livepaper

Livepaper calls these functions on your page if they exist:

```js
// Each setting, once when the page loads and again whenever it changes.
function livelyPropertyListener(name, value) {
  if (name === 'count') settings.count = value;
}

// When Livepaper pauses or resumes. Optional: pausing already works without it.
function livelyWallpaperPlaybackChanged(json) {
  const { IsPaused } = JSON.parse(json);
}
```

If your wallpaper follows the mouse, listen for `mousemove` or `pointermove` as usual. Livepaper sends them even though the desktop gets the clicks.

## The thumbnail

960×540 JPEG, under 400 KB, showing what people will really see. With Xcode installed, Livepaper can render it for you:

```sh
scripts/render-thumbnails.sh ocean-dusk
```

Otherwise, open the page in a browser at 1920×1080, take a screenshot, and resize it.

## Try it

In Livepaper, choose **+ › Import Files…** and pick your folder, or drag the folder onto the gallery. Let it run for a while. Check that your Mac stays cool and that it looks right on a laptop screen and on a wide display.

Then check it the way the pull request will:

```sh
node scripts/build-catalog.mjs --validate
```
