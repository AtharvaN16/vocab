#!/bin/sh
# Draws the deck screen, card and words from the app's own SwiftUI (no window, no simulator), then builds ../card-light.html.
# Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
sed -i '' 's/^@main$//' "$D/VocabApp.swift"
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$D/Theme.swift"
sed -i '' 's/let cx = Self.rest.x - x \* 0.5,/let cx = Self.rest.x - x * 0.5 - MockLight.drag \/ 327,/; s/rendersAsynchronously: true/rendersAsynchronously: false/; s/        \.opacity(shown)$/        .opacity(shown)/' "$D/CardHeart.swift"
sed -i '' 's/color: .white.opacity(peak \* \$0.strength)/color: .white.opacity(peak * MockLight.boost * $0.strength)/; s/private static let stops = falloff/private static var stops: [Gradient.Stop] { falloff/; s/location: \$0.at) }$/location: $0.at) } }/' "$D/CardHeart.swift"
sed -i '' 's/private static let rim = Gradient(stops: \[.init(color: .white.opacity(0.08)/private static var rim: Gradient { Gradient(stops: [.init(color: .white.opacity(0.08 * MockLight.boost)/; s/.init(color: .white.opacity(0), location: 0.4)\])$/.init(color: .white.opacity(0), location: 0.4)]) }/' "$D/CardHeart.swift"
echo 'enum MockLight { nonisolated(unsafe) static var drag = 0.0; nonisolated(unsafe) static var boost = 1.0 }' > "$D/MockLight.swift"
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
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_CARD_LIGHT_OUT="$W/out" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
cd "$here"
for n in screen near far text-0 text-1 text-2 text-3 text-4 text-5 text-6; do cwebp -quiet -lossless "$W/out/$n.png" -o "img/$n.webp"; done
cwebp -quiet -q 92 "$W/out/base.png" -o img/base.webp
cp "$W/out/paths.json" img/paths.json
python3 build.py
