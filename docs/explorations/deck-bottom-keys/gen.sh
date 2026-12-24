#!/bin/sh
# Renders the card face, heart and symbols from the app's own parts, then builds the page (needs swiftc on macOS).
cd "$(dirname "$0")"
A=../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  echo 'extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }'
  sed -n '/^nonisolated private func hex/,/^}/p' $A/Theme.swift | sed 's/nonisolated private func/nonisolated func/'
  sed -n '/^extension EnvironmentValues/,/^struct SectionMotif/p' $A/SectionMotif.swift | sed '$d'
  sed -n '/^struct SectionMotif/,$p' $A/SectionMotif.swift
  sed -n '/^struct CardHeart/,/^}/p' $A/CardHeart.swift
  sed -n '/^nonisolated struct EditIcon:/,/^}/p;/^nonisolated struct EditIconCut/,/^}/p;/^struct FilledIcon/,/^}/p' $A/Icons.swift
  sed -n '/^nonisolated struct TrashIcon/,/^}/p' $A/Icons.swift
  echo 'final class Obscurity { var isOn = false }'; echo 'extension EnvironmentValues { @Entry var pageObscured: Obscurity? = nil }'
  echo 'extension Color { static var ink: Color { Color(white: 0.88) } }'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error"
$T/render "$PWD/img" "$PWD/$A/Assets.xcassets/CardGrain.imageset/dark.png" && cwebp -quiet -q 96 img/card.png -o img/card.webp && rm img/card.png && python3 build.py
