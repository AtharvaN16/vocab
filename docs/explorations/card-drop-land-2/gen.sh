#!/bin/sh
# Draws the parts this page adds (small cards of each collection, the New collection row, the two pills) from a changed copy of the app's code: no window, simulator or phone. Then builds ../card-drop-land-2.html.
# Everything else (deck, rows, toast, bookmark) comes from ../card-drop-land/img. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); lab="$here/../card-entry/source"; one="$here/../card-drop-land"; W=${1:-$(mktemp -d)}; mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/out" "$W/stage" "$W/home"
cp "$lab/Package.swift" "$W/pkg/"; cp "$here/Parts2.swift" "$W/pkg/Tests/VocabTests/"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$here/../../../app/Vocab/" "$W/stage/"
python3 "$lab/patch.py" "$W/stage"; cp "$lab/Lab.swift" "$W/stage/"; python3 "$one/patch.py" "$W/stage"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"
cd "$W/pkg"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_PARTS_OUT="$W/out" nice xcodebuild test -jobs 4 -scheme Vocab -destination 'platform=macOS,variant=Mac Catalyst' \
  -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
for f in "$W"/out/*.png; do cwebp -quiet -q 90 -alpha_q 95 "$f" -o "$here/img/$(basename "$f" .png).webp"; done
[ -f "$here/build.py" ] && python3 "$here/build.py"
