#!/bin/sh
# Copies the catalog's wallpapers into the app, so they work offline and before the online
# gallery is reachable. Runs as a build phase.
set -e
src="${SRCROOT}/Wallpapers"
dst="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/Wallpapers"
rm -rf "$dst"
mkdir -p "$dst"
if [ -d "$src" ]; then
  rsync -a --delete --exclude '.DS_Store' "$src/" "$dst/"
fi
