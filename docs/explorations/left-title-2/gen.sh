#!/bin/sh
# Draws the headers (render.swift) and turns them into pictures for the page. Takes some seconds. No window.
set -e
here=$(cd "$(dirname "$0")" && pwd); W=$(mktemp -d); mkdir -p "$W/out" "$here/img"
dwebp -quiet "$here/../left-title/img/today-0.webp" -o "$W/deck.png"
swiftc -O -o "$W/render" "$here/render.swift"; "$W/render" "$W/deck.png" "$W/out"
cd "$W/out"; ls *.png | xargs -P 6 -I{} sh -c 'cwebp -quiet -q 88 -alpha_q 95 "$1" -o "$2/img/${1%.png}.webp"' _ {} "$here"
cp heights.json "$here/"; rm -rf "$W"
