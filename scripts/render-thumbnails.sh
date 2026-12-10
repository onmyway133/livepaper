#!/bin/sh
# Renders thumbnail.jpg (960×540) for wallpapers in Wallpapers/ with the app's own web renderer.
#
#   scripts/render-thumbnails.sh               every wallpaper that has no thumbnail yet
#   scripts/render-thumbnails.sh my-wallpaper  just one, replacing its thumbnail
#
# Builds the app first. Needs Xcode 27.2 or later.
set -e
cd "$(dirname "$0")/.."

xcodebuild -project Livepaper.xcodeproj -scheme Livepaper -configuration Debug \
    -derivedDataPath build/DerivedData build -quiet

app="build/DerivedData/Build/Products/Debug/Livepaper.app/Contents/MacOS/Livepaper"
if [ -n "$1" ]; then
    LIVEPAPER_FORCE=1 LIVEPAPER_ONLY="$1" LIVEPAPER_RENDER_THUMBNAILS="$PWD/Wallpapers" "$app"
else
    LIVEPAPER_RENDER_THUMBNAILS="$PWD/Wallpapers" "$app"
fi
