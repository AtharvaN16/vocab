#!/bin/sh
# Renders the translate key, the chevrons and the check, then builds ../translate-halves.html. The other images come from ../translate-search/img.
cd "$(dirname "$0")"
T=$(mktemp -d); mkdir "$T/png"
swiftc -parse-as-library render.swift -o "$T/render" && "$T/render" "$T/png" || exit 1
for f in "$T"/png/*.png; do cwebp -quiet -lossless "$f" -o "img/$(basename "$f" .png).webp"; done
rm -r "$T"
python3 build.py
