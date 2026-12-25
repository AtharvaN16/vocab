#!/bin/sh
# Word page parts, part 7: motifs, heart and key glyphs from the app's own SwiftUI, then the page (needs swiftc and cwebp on macOS).
cd "$(dirname "$0")"
A=../../../../app/Vocab
T=$(mktemp -d); mkdir -p img; rm -f img/*
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  sed -n '/^extension EnvironmentValues/,/^struct SectionMotif/p' $A/SectionMotif.swift | sed '$d'
  sed -n '/^struct SectionMotif/,$p' $A/SectionMotif.swift | sed 's/nonisolated private struct Ghost/nonisolated struct Ghost/'
  sed -n '/^struct CardHeart/,/^}/p' $A/CardHeart.swift
  sed -n '/^nonisolated struct EditIcon:/,/^}/p;/^nonisolated struct EditIconCut/,/^}/p;/^nonisolated struct BookmarkIcon/,/^}/p;/^struct FilledIcon/,/^}/p;/^nonisolated struct TrashIcon/,/^}/p' $A/Icons.swift
  sed -n '/^nonisolated struct SparkleShape/,/^}/p' $A/AISparkle.swift
  echo 'final class PageObscurity { var isOn = false }'; echo 'extension EnvironmentValues { @Entry var pageObscured: PageObscurity? = nil }'
  echo 'extension Color { static var ink: Color { Color(white: 0.88) } }'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error"
$T/render "$PWD/img" && for f in img/*.png; do cwebp -quiet -lossless "$f" -o "${f%.png}.webp" && rm "$f"; done
cp $A/Assets.xcassets/CardGrain.imageset/dark.png img/grain.png
cp ../../deck-bottom-keys/img/s-study-dumbbell.png img/dumbbell.png; cp ../../deck-bottom-keys/img/s-ellipsis.png img/ellipsis.png
rm -rf $T; python3 build.py
