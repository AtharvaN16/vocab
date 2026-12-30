#!/bin/sh
# Draws every layer of the deck and the word page from the app's own SwiftUI (no window, no simulator), then builds ../card-open.html.
# Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
cd "$D"
sed -i '' 's/^@main$//' VocabApp.swift
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' Theme.swift
sed -i '' 's/rendersAsynchronously: true/rendersAsynchronously: false/' CardHeart.swift
sed -i '' 's/Image(tile.flag.asset)/Image(tile.flag.asset, bundle: .module)/; s/Image(language.flag.asset)/Image(language.flag.asset, bundle: .module)/' RootLanguage.swift FlagMark.swift
sed -i '' 's/ProcessInfo.processInfo.arguments/Mock.list/g; s/private var currentID = Chunk.meaningID/private var currentID = Mock.section/; s/private var cardTrack = CardTrack()/private var cardTrack = Mock.track/' WordDetailView.swift
sed -i '' 's/ignoresSafeArea().modifier(OpeningLanded(opening: opening))/ignoresSafeArea().modifier(OpeningLanded(opening: opening)).mock("bg")/; s/\.modifier(OpeningKey(opening: opening, trailing: false))/&.mock("x")/; s/\.modifier(OpeningKey(opening: opening, trailing: true))/&.mock("edit")/; s/Text(displayWord).lineLimit(1)/&.mock("word")/; s/\.offset(y: -Self.speakerLift)$/&.mock("speaker")/' WordDetailView.swift
awk '/modifier\(OpeningKeyFades\(opening: opening\)\)/ { n++; sub(/$/, n == 1 ? ".mock(\"ask\")" : n == 2 ? ".mock(\"save\")" : "") } { print }' WordDetailView.swift > t && mv t WordDetailView.swift
sed -i '' 's/\.modifier(OpeningLanded(opening: opening, on: on))/&.mock("plate")/; s/page.top.modifier(PagePose(track: track, roll: roll, far: 76))/&.mock("top")/; s/foot.modifier(PagePose(track: track, roll: roll, far: 48))/&.mock("foot")/; s/\.offset(x: Self.margin + box.width + CardDots.lead, y: CardDots.middle \* box.height)/&.mock("dots")/; s/\.offset(x: shift + tileX)/&.mock("tile")/; s/\.offset(x: shift + row.x\[i\])/&.mock("tab\\(i)")/' WordCards.swift
sed -i '' 's/\.background { Theme.page.ignoresSafeArea().modifier(OpeningLanded(opening: opening)) }/.background { Theme.page.ignoresSafeArea().modifier(OpeningLanded(opening: opening)).mock("bg") }/' Backdrop.swift
cat > Mock.swift <<'M'
import SwiftUI
enum Mock {
    nonisolated(unsafe) static var list: [String] = []
    static var section = "meaning"
    static var track = CardTrack()
    static var only: Set<String> = []
}
extension View {
    func mock(_ name: String) -> some View { opacity(Mock.only.isEmpty || Mock.only.contains(name) ? 1 : 0) }
}
M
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
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_CARD_OPEN_OUT="$W/out" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
for f in "$W/out"/*.png; do n=$(basename "$f" .png)
  case $n in s-*|p-bg|p-word|c-text|c-heart) continue;; cast|grain|light|near|far|p-plate) q="-q 92";; *) q="-lossless";; esac
  cwebp -quiet $q "$f" -o "$here/img/$n.webp"
done
cp "$W/out/paths.json" "$W/out/rects.json" "$here/img/"; python3 "$here/build.py"
