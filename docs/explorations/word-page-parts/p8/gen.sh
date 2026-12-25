#!/bin/sh
# Word page parts, part 8: the app's own hold-to-add key; every other picture comes from part 7 (needs swiftc and cwebp on macOS).
cd "$(dirname "$0")"
A=../../../../app/Vocab; T=$(mktemp -d); mkdir -p img
{
  echo "import SwiftUI"; echo "import AppKit"; echo 'extension Color { static var ink: Color { Color(white: 0.88) } }'
  sed -n '/^struct RaisedFace/,/^}/p' $A/WordPills.swift
  sed -n '/^enum AddMark/,$p' $A/HoldToAdd.swift | sed '/^struct RaisedRing/,$d'
} > $T/parts.swift
swiftc -parse-as-library $T/parts.swift render.swift -o $T/render 2>&1 | grep error
$T/render "$PWD/img" && cwebp -quiet -lossless img/add.png -o img/add.webp && rm img/add.png
for f in m-def m-ex m-syn m-ant m-ori g-def g-ex g-syn g-ant g-ori s-x s-ask s-save s-edit s-speaker s-check status; do cp ../p7/img/$f.webp img/; done
python3 build.py
