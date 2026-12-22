#!/bin/sh
# Renders today vs proposal for the six look trade-offs from the app's SwiftUI (needs swiftc + ffmpeg on macOS).
cd "$(dirname "$0")"
A=../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"
  sed -n '/^nonisolated struct ExampleWord: TextAttribute {}/p' $A/WordDetailView.swift
  sed -n '/^struct WordHighlight: TextRenderer {/,/^}/p' $A/WordDetailView.swift | sed 's/StreamingAnswer.duration/0.5/'
  sed -n '/^nonisolated private struct RimPath: Shape {/,/^}/p' $A/AskGlow.swift | sed 's/nonisolated private struct/struct/'
} > $T/parts.swift
swiftc -O -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error" ; $T/render "$PWD" "$T" "$@"
rm -rf "$T"
