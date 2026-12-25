#!/bin/sh
# Renders the add flow's parts from the app's SwiftUI values and shapes, then builds ../add-payoff.html.
cd "$(dirname "$0")"
A=../../../app/Vocab
T=$(mktemp -d); mkdir "$T/png"
{ echo "import SwiftUI"
  sed -n '/struct SparkleShape/,/^}/p' $A/*.swift
  sed -n '/struct EqualWidthHStack/,/^}/p' $A/SearchView.swift
  sed -n '/struct MicWaveShape/,/^}/p' $A/SearchView.swift
} | sed 's/^nonisolated private /nonisolated /;s/^private //' > "$T/parts.swift"
swiftc -parse-as-library "$T/parts.swift" render.swift -o "$T/render" && "$T/render" "$T/png" "$A/Assets.xcassets/CardGrain.imageset/dark.png" || exit 1
for f in "$T"/png/*.png; do n=$(basename "$f" .png); q="-lossless"; case "$n" in *-paper) q="-q 90";; esac; cwebp -quiet $q "$f" -o "img/$n.webp"; done
rm -r "$T"
python3 build.py
