#!/bin/sh
# Renders the deck screen, card surface and card text from the app's SwiftUI values, then builds ../card-swipe.html.
cd "$(dirname "$0")"
T=$(mktemp -d); G=$(ls ../../../app/Vocab/Assets.xcassets/CardGrain.imageset/*.png | head -1)
swiftc -parse-as-library render.swift -o "$T/render" && "$T/render" "$T" "$G" || exit 1
for f in "$T"/*.png; do n=$(basename "$f" .png); q="-lossless"; [ "$n" = surface ] && q="-q 88"; cwebp -quiet $q "$f" -o "img/$n.webp"; done
rm -r "$T"
python3 build.py
