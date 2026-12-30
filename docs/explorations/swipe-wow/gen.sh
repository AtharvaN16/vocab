#!/bin/sh
# Draws the words from the app's own SwiftUI (no window, no simulator), then builds ../swipe-wow.html.
# Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
sed -i '' 's/^@main$//' "$D/VocabApp.swift"
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$D/Theme.swift"
cat > "$W/pkg/Package.swift" <<'P'
// swift-tools-version: 6.2
import PackageDescription
let flags: [SwiftSetting] = [.defaultIsolation(MainActor.self), .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"), .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
  .enableUpcomingFeature("InferSendableFromCaptures"), .enableUpcomingFeature("DisableOutwardActorInference")]
let package = Package(name: "Vocab", platforms: [.iOS(.v26), .macCatalyst(.v26)],
  products: [.library(name: "Vocab", targets: ["Vocab"])],
  targets: [.target(name: "Vocab", resources: [.process("Assets.xcassets")], swiftSettings: flags),
            .testTarget(name: "VocabTests", dependencies: ["Vocab"], swiftSettings: flags)])
P
cp "$here/RenderTests.swift" "$W/pkg/Tests/VocabTests/"
cd "$W/pkg"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_WOW_OUT="$W/out" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
cd "$here"
i=0; while [ $i -lt 20 ]; do cwebp -quiet -near_lossless 60 "$W/out/text-$i.png" -o "img/text-$i.webp"; i=$((i+1)); done
python3 build.py
