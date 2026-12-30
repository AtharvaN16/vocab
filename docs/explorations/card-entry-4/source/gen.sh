#!/bin/sh
# Films today and the user's two picks, the whole way from the deck to a card and back, from a changed copy of the app's code; four.py holds the change.
# Shares everything else with card-entry, card-entry-2 and card-entry-3. app/ is not changed. No window, simulator or phone. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); up="$here/../.."; one="$up/card-entry/source"; W=${1:-$(mktemp -d)}
mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/film" "$W/stage"
cp "$one/Package.swift" "$W/pkg/"; cp "$one/EntryShots.swift" "$W/shots.swift"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$up/../../app/Vocab/" "$W/stage/"
python3 "$one/patch.py" "$W/stage"; cp "$one/Lab.swift" "$W/stage/"
python3 "$up/card-entry-2/source/two.py" "$W/stage" "$W/shots.swift"; python3 "$up/card-entry-3/source/three.py" "$W/stage" "$W/shots.swift"; python3 "$here/four.py" "$W/stage" "$W/shots.swift"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"; rsync -c "$W/shots.swift" "$W/pkg/Tests/VocabTests/EntryShots.swift"
cd "$W/pkg"; D='platform=macOS,variant=Mac Catalyst'
xcodebuild build-for-testing -scheme Vocab -destination "$D" -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/build.log" 2>&1 || { grep "error:" "$W/build.log" | sort -u | head; exit 1; }
R=$(ls -t "$W"/dd/Build/Products/*.xctestrun | head -1)
for p in deckall-now deckall-pick; do mkdir -p "$W/home-$p"
  TEST_RUNNER_CFFIXED_USER_HOME="$W/home-$p" TEST_RUNNER_FILM_OUT="$W/film" TEST_RUNNER_PART=$p xcodebuild test-without-building -xctestrun "$R" -destination "$D" \
    -derivedDataPath "$W/dd-$p" -only-testing:VocabTests/EntryShots > "$W/$p.log" 2>&1 && echo "$p filmed" || echo "$p failed" & done; wait
bash "$here/enc.sh" "$W/film" "$here/.." 19 1624
