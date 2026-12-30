#!/bin/sh
# Draws the word pages from the app's own SwiftUI (no window, no simulator), then builds ../translation-cards.html.
# patch.py adds the three concepts to a copy of the code; app/ is not changed. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home"
cp "$here/Package.swift" "$W/pkg/"; cp "$here/RenderTests.swift" "$W/pkg/Tests/VocabTests/"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
sed -i '' 's/private(set) var/var/' "$D/PageOpening.swift"
sed -i '' 's/^@main$//' "$D/VocabApp.swift"
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$D/Theme.swift"
sed -i '' 's/Image(tile.flag.asset)/Image(tile.flag.asset, bundle: .module)/; s/Image(language.flag.asset)/Image(language.flag.asset, bundle: .module)/' "$D/RootLanguage.swift" "$D/FlagMark.swift"
sed -i '' 's/ProcessInfo.processInfo.arguments/DemoArgs.list/g; s/private var currentID = Chunk.meaningID/private var currentID = DemoArgs.section/; s/private var editing = false/private var editing = DemoArgs.editing/; s/private var cardTrack = CardTrack()/private var cardTrack = DemoArgs.track/' "$D/WordDetailView.swift"
printf 'enum DemoArgs { nonisolated(unsafe) static var list: [String] = []; static var section = "meaning"; static var editing = false; static var track = CardTrack() }' > "$D/DemoArgs.swift"
python3 "$here/patch.py" "$D"
cd "$W/pkg"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_SHOT_OUT="$W/out" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
for f in "$W"/out/*.png; do cwebp -quiet -q 94 -m 6 "$f" -o "$here/img/$(basename "$f" .png).webp"; done
python3 "$here/build.py"
