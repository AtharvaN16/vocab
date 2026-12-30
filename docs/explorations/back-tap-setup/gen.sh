#!/bin/sh
# Draws the pages of ../back-tap-setup.html from Rune's own SwiftUI with the plain compiler (no Xcode build, little disk).
# Usage: gen.sh <work folder> <app folder>. The first run compiles the app (2 minutes). Later runs compile only Guide.swift (seconds); empty the work folder after a change in the app.
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:?work folder}; app=${2:?app folder}; D="$W/src"; mkdir -p "$D" "$W/out" "$W/home" "$W/pics"
SDK=$(xcrun --sdk macosx --show-sdk-path); I="$SDK/System/iOSSupport"
swift() {
  nice -n 5 xcrun swiftc -swift-version 6 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances \
    -enable-upcoming-feature GlobalActorIsolatedTypesUsability -enable-upcoming-feature InferSendableFromCaptures -enable-upcoming-feature DisableOutwardActorInference \
    -D DEBUG -Onone -parse-as-library -target arm64-apple-ios26.0-macabi -sdk "$SDK" -Fsystem "$I/System/Library/Frameworks" -I "$I/usr/lib/swift" -L "$I/usr/lib/swift" \
    -plugin-path "$(xcode-select -p)/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins" -module-cache-path "$W/cache" "$@" 2>"$W/err.txt" || { grep error: "$W/err.txt" | sort -u | cut -c1-240 | head -20; exit 1; }
}
if [ ! -f "$W/libVocab.dylib" ]; then
  cp "$app"/Vocab/*.swift "$D/"; sed -i '' 's/^@main$//' "$D/VocabApp.swift"; python3 "$here/patch.py" "$D"
  swift -j 6 -enable-testing -module-name Vocab -emit-module -emit-module-path "$W/Vocab.swiftmodule" -emit-library -Xlinker -install_name -Xlinker "$W/libVocab.dylib" "$D"/*.swift -o "$W/libVocab.dylib"
fi
ffmpeg -y -loglevel error -i "$here/../back-tap/img/deck.webp" "$W/pics/deck.png"; ffmpeg -y -loglevel error -i "$here/../word-cards-next/img/status.webp" "$W/pics/status.png"
swift -module-name Guide -I "$W" "$here/Guide.swift" "$W/libVocab.dylib" -o "$W/draw"
CFFIXED_USER_HOME="$W/home" "$W/draw" "$W/out" "$W/pics" "$app/Vocab/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
for f in "$W"/out/*.png; do ffmpeg -y -loglevel error -i "$f" -c:v libwebp -quality 88 "$here/img/$(basename "$f" .png).webp"; done
