#!/bin/sh
# Draws the cards of the word page with the app's own code (no window, no simulator, no phone), then converts them for the page.
# Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home" "$here/img"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
sed -i '' 's/^@main$//' "$D/VocabApp.swift"
sed -i '' 's/Image(paper.rawValue)/Image(paper.rawValue, bundle: .module)/' "$D/Theme.swift"
sed -i '' 's/Image(language.flag.asset)/Image(language.flag.asset, bundle: .module)/' "$D/FlagMark.swift"
sed -i '' 's/@State private var pile = PileTrack(cards: CardTrack())/@State private var pile = Lab.pile/' "$D/WordDetailView.swift"
sed -i '' 's/@State private var ready = false/@State private var ready = true/; s/screen = KeyWindow.metrics.size.height/screen: CGFloat = 812/' "$D/WordPile.swift"
sed -i '' 's/@ObservationIgnored private var reach/@ObservationIgnored var reach/' "$D/PileTrack.swift"
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$D/IslandSearch.swift"
sed -i '' 's/Image(tile.flag.asset)/Image(tile.flag.asset, bundle: .module)/' "$D/RootLanguage.swift"
sed -i '' 's/ShaderLibrary\./ShaderLibrary.bundle(.module)./' "$D"/*.swift
echo 'import SwiftUI
@MainActor enum Lab { static var cards: [WordCard] = []; static var pile = PileTrack(cards: CardTrack()) }' > "$D/Lab.swift"
python3 - "$D/WordPile.swift" <<'P'
import sys, pathlib
p = pathlib.Path(sys.argv[1]); s = p.read_text(); a = "private func pile(_ plan: PilePlan, above: CGFloat, screen: CGFloat) -> some View {\n        ZStack"
assert s.count(a) == 1; p.write_text(s.replace(a, a.replace("        ZStack", "        Lab.cards = cards\n        return ZStack")))
P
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
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_WOW_OUT="$W/out" nice xcodebuild test -jobs 4 -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
grep CARDS "$W/log.txt"
cd "$W/out"; for f in *.png; do n=$(basename "$f" .png); case $n in page-*|t-*|deck-*) ;; g-gear|g-plus|g-cards|g-shuffle|g-quiz) cwebp -quiet -q 90 "$f" -o "$here/img/d-${n#g-}.webp" ;; *) cwebp -quiet -q 86 -alpha_q 90 "$f" -o "$here/img/$n.webp" ;; esac; done
cp s-size.json c-size.json "$here/"; rm -rf "$W/dd"
