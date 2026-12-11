# Contributing to Livepaper

Thanks for helping! The most fun way to contribute is to add a wallpaper. Fixes and features for the app are welcome too. For anything big, open an issue first so we can agree on the plan.

## Submit a wallpaper

1. Fork this repository.
2. Make a folder in `Wallpapers/` named in lowercase with dashes, like `Wallpapers/ocean-dusk/`.
3. Put your wallpaper in it, with a `LivelyInfo.json` that describes it and a 960×540 `thumbnail.jpg`. [Making a wallpaper](docs/wallpaper-format.md) walks through every file.
4. Check it:

   ```sh
   node scripts/build-catalog.mjs --validate
   ```

5. Open a pull request. The same check runs on it. After it's merged, your wallpaper appears in everyone's **Online** tab.

You don't need to touch `catalog.json`. It's rebuilt after every merge.

### The rules, in short

- **It's yours to share.** You made it, or its license lets anyone share and change it: MIT, Apache-2.0, BSD, ISC, CC0, CC BY, CC BY-SA, or the Unlicense. If you adapted someone's work, link the original. Clips from stock video sites usually can't be shared as wallpapers, so please leave those out.
- **It works offline.** Everything it needs is in its folder. No scripts, fonts, or images from other servers.
- **It's small.** Under 25 MB for the folder, 20 MB for any one file.
- **It's gentle.** It runs all day on someone's Mac, so keep it light, and offer a quality setting if it's heavy.
- **It's just a wallpaper.** Web pages, videos, GIFs, and pictures only. No apps or scripts.
- **It's fine for work.** Nothing violent, sexual, or hateful, and no logos or characters you don't own.

## Change the app

See [Building and how it works](docs/building.md). Keep pull requests small, and say what changed and why. By contributing code, you agree it's licensed under the AGPL-3.0 like the rest of Livepaper.
