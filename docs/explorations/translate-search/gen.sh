#!/bin/sh
# Renders the search box parts from the app's SwiftUI, then builds ../translate-search.html. The other images come from ../add-payoff.
cd "$(dirname "$0")"
A=../../../app/Vocab
T=$(mktemp -d); mkdir "$T/png"
{ echo "import SwiftUI"
  sed -n '/struct SparkleShape/,/^}/p' $A/*.swift
  sed -n '/struct MicWaveShape/,/^}/p' $A/SearchView.swift
  sed -n '/^struct RaisedFace/,/^}/p' $A/WordPills.swift
  sed -n '/^struct RaisedRing/,/^}/p' $A/HoldToAdd.swift
  sed -n '/^struct RaisedKey/,/^}/p' $A/HoldToAdd.swift
} | sed 's/^nonisolated private /nonisolated /;s/^private //' > "$T/parts.swift"
swiftc -parse-as-library "$T/parts.swift" render.swift -o "$T/render" && "$T/render" "$T/png" || exit 1
for f in "$T"/png/*.png; do cwebp -quiet -lossless "$f" -o "img/$(basename "$f" .png).webp"; done
rm -r "$T"
python3 build.py
