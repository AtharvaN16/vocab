#!/bin/sh
# Films both openings, today and new, from a changed copy of the app's code. app/ is not changed. No window, simulator or phone.
# new.py holds the entry effect; Lab.swift holds the hand-moved clock. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:-$(mktemp -d)}; mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/film" "$W/stage"
cp "$here/Package.swift" "$W/pkg/"; cp "$here/EntryShots.swift" "$W/pkg/Tests/VocabTests/"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$here/../../../../app/Vocab/" "$W/stage/"
python3 "$here/patch.py" "$W/stage"; cp "$here/Lab.swift" "$W/stage/"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"
cd "$W/pkg"; D='platform=macOS,variant=Mac Catalyst'
xcodebuild build-for-testing -scheme Vocab -destination "$D" -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/build.log" 2>&1 || { grep "error:" "$W/build.log" | sort -u | head; exit 1; }
R=$(ls -t "$W"/dd/Build/Products/*.xctestrun | head -1)
for p in pile-now pile-new deck-now deck-new; do mkdir -p "$W/home-$p"
  TEST_RUNNER_CFFIXED_USER_HOME="$W/home-$p" TEST_RUNNER_FILM_OUT="$W/film" TEST_RUNNER_PART=$p xcodebuild test-without-building -xctestrun "$R" -destination "$D" \
    -derivedDataPath "$W/dd-$p" -only-testing:VocabTests/EntryShots > "$W/$p.log" 2>&1 && echo "$p filmed" || echo "$p failed" & done; wait
bash "$here/enc.sh" "$W/film" "$here/.." 19 1624; python3 "$here/build.py"
