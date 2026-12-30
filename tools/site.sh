#!/bin/sh
# tools/site.sh [deploy]: builds the landing page and web game into dist/.
set -e
cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}
mkdir -p dist/play
cp -R site/. dist/
cp icon.svg dist/
"$G" --headless --script "$PWD/tools/pack.gd" -- "$PWD" "$PWD/dist/play"
T="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable/web_nothreads_release.zip"
unzip -oq "$T" godot.js godot.wasm godot.audio.worklet.js godot.audio.position.worklet.js -d dist/play
gzip -9 -f dist/play/godot.wasm
mv dist/play/Sterling.pck dist/play/sterling.pck
rm -f dist/play/icon.png
[ "$1" = deploy ] || exit 0
env -u CLOUDFLARE_API_TOKEN npx -y wrangler pages deploy dist --project-name sterling --branch main --commit-dirty=true
