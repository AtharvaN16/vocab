#!/bin/sh
# Renders today's pinch and the proposal from the pinch maths in CollectionStack.swift (needs swiftc + ffmpeg on macOS).
cd "$(dirname "$0")"
A=../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  sed -n '/^nonisolated private func hex/,/^}/p' $A/Theme.swift | sed 's/nonisolated private func/nonisolated func/'
  sed -n '/^enum CollectionColor/,/^struct CollectionMark/p' $A/Theme.swift | sed '$d'
  sed -n '/^struct CollectionMark/,/^@MainActor final class SpeakerDelegate/p' $A/Theme.swift | sed '$d'
} > $T/parts.swift
swiftc -O -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error" ; $T/render "$PWD" "$T" "$@"
rm -rf "$T"
