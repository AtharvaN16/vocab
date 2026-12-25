#!/bin/sh
# Renders every box from SwiftUI (real type, corners and icons), then builds the page. Needs swiftc and cwebp on macOS.
cd "$(dirname "$0")"
T=$(mktemp -d)
swiftc -parse-as-library render.swift -o $T/render || exit 1
mkdir -p img
$T/render "$PWD/img" || exit 1
ls img/*.png | xargs -P 4 -I{} sh -c 'cwebp -quiet -q 92 "$1" -o "${1%.png}.webp" && rm "$1"' _ {}
python3 build.py
