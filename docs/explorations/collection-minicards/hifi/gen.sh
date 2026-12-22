#!/bin/sh
# Renders the hi-fi collection page from the app's real parts (needs swiftc on macOS).
cd "$(dirname "$0")"
A=../../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  sed -n '/^nonisolated private func hex/,/^}/p' $A/Theme.swift | sed 's/nonisolated private func/nonisolated func/'
  sed -n '/^enum CollectionColor/,/^struct CollectionMark/p' $A/Theme.swift | sed '$d'
  sed -n '/^struct CollectionMark/,/^@MainActor final class SpeakerDelegate/p' $A/Theme.swift | sed '$d'
  sed -n '/^extension EnvironmentValues/,/^struct SectionMotif/p' $A/SectionMotif.swift | sed '$d'
  sed -n '/^struct SectionMotif/,$p' $A/SectionMotif.swift
  sed -n '/^nonisolated struct EditIcon:/,/^}/p;/^nonisolated struct EditIconCut/,/^}/p;/^struct FilledIcon/,/^}/p' $A/Icons.swift
  sed -n '/^nonisolated struct TrashIcon/,/^}/p' $A/Icons.swift
  echo 'extension EnvironmentValues { @Entry var pageObscured = false }'
  echo 'extension Color { static var ink: Color { Color(white: 0.88) } }'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep -E "error" ; $T/render "$PWD"
