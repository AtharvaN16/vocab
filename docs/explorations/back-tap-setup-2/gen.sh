#!/bin/sh
# Draws the pages of ../back-tap-setup-2.html in SwiftUI with Rune's Theme.swift. Seconds, no Xcode build. Usage: gen.sh <work folder> <app folder>
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:?work folder}; app=${2:?app folder}; mkdir -p "$W/out" "$W/home" "$W/pics"
ffmpeg -y -loglevel error -i "$here/../back-tap/img/deck.webp" "$W/pics/deck.png"; ffmpeg -y -loglevel error -i "$here/../word-cards-next/img/status.webp" "$W/pics/status.png"
# only the greys, inks and sizes: the rest of Theme.swift needs the whole app
sed '/^nonisolated struct WordTone/,$d' "$app/Vocab/Theme.swift" > "$W/Theme.swift"
SDK=$(xcrun --sdk macosx --show-sdk-path); I="$SDK/System/iOSSupport"
xcrun swiftc -swift-version 6 -default-isolation MainActor -Onone -parse-as-library -module-name Guide -target arm64-apple-ios26.0-macabi -sdk "$SDK" -Fsystem "$I/System/Library/Frameworks" -I "$I/usr/lib/swift" -L "$I/usr/lib/swift" \
  -module-cache-path "$W/cache" "$W/Theme.swift" "$here/Guide.swift" -o "$W/draw" 2>"$W/err.txt" || { grep error: "$W/err.txt" | sort -u | cut -c1-240 | head -20; exit 1; }
CFFIXED_USER_HOME="$W/home" "$W/draw" "$W/out" "$W/pics" "$app/Vocab/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
for f in "$W"/out/*.png; do ffmpeg -y -loglevel error -i "$f" -c:v libwebp -quality 88 "$here/img/$(basename "$f" .png).webp"; done
