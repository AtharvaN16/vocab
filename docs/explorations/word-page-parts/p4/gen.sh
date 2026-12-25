#!/bin/sh
# Word page parts, part 4: three answers to what the open gives you from the app's own parts (needs swiftc on macOS).
cd "$(dirname "$0")"
A=../../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  sed -n '/^extension EnvironmentValues/,/^struct SectionMotif/p' $A/SectionMotif.swift | sed '$d'
  sed -n '/^struct SectionMotif/,$p' $A/SectionMotif.swift | sed 's/nonisolated private struct Ghost/nonisolated struct Ghost/'
  sed -n '/^nonisolated struct EditIcon:/,/^}/p;/^nonisolated struct EditIconCut/,/^}/p;/^nonisolated struct BookmarkIcon/,/^}/p;/^struct FilledIcon/,/^}/p;/^nonisolated struct TrashIcon/,/^}/p' $A/Icons.swift
  sed -n '/^nonisolated struct SparkleShape/,/^}/p' $A/AISparkle.swift
  sed -n '/^nonisolated private struct PlusCrossShape/,/^}/p' $A/IslandSearch.swift | sed 's/nonisolated private struct/nonisolated struct/'
  sed -n '/^struct RaisedFace/,/^}/p' $A/WordPills.swift
  sed -n '/^nonisolated struct MorphGlyph/,/^}/p;/^nonisolated struct GlyphLines/,/^}/p' $A/HoldToAdd.swift
  echo 'final class PageObscurity { var isOn = false }'; echo 'extension EnvironmentValues { @Entry var pageObscured: PageObscurity? = nil }'
  echo 'extension Color { static var ink: Color { Color(white: 0.88) } }'
  echo 'enum Theme { static let raisedTop = Color(white: 0.25); static let raisedBottom = Color(white: 0.19) }'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error" ; $T/render "$PWD/img"
