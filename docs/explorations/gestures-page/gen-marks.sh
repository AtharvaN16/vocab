#!/bin/sh
# Renders the app's real CollectionMark and Favorites heart to img/ (needs swiftc on macOS).
A=../../../app/Vocab
T=$(mktemp -d)
{
  echo "import SwiftUI"; echo "import AppKit"; echo "typealias UIColor = NSColor"
  sed -n '/^nonisolated private func hex/,/^}/p' $A/Theme.swift | sed 's/nonisolated private func/nonisolated func/'
  sed -n '/^enum CollectionColor/,/^struct CollectionMark/p' $A/Theme.swift | sed '$d'
  sed -n '/^struct CollectionMark/,/^@MainActor final class SpeakerDelegate/p' $A/Theme.swift | sed '$d'
  sed -n '/^extension EnvironmentValues/,/^struct SectionMotif/p' $A/SectionMotif.swift | sed '$d'
  sed -n '/^struct SectionMotif/,$p' $A/SectionMotif.swift
  echo 'extension EnvironmentValues { @Entry var pageObscured = false }'
  echo 'extension Color { static var ink: Color { Color(white: 0.96) } }'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render-marks.swift -o $T/render && $T/render "$T" && cp $T/heart.png $T/mark-sky.png $T/mark-peach.png img/
