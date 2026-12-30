#!/bin/sh
# Draws the whole deck with each header from a changed copy of the app's code. app/ is not changed. No window, simulator or phone. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:-$(mktemp -d)}; mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/out" "$W/stage" "$W/home" "$here/img"
cp "$here/../card-entry/source/Package.swift" "$W/pkg/"; cp "$here/HeaderShots.swift" "$W/pkg/Tests/VocabTests/"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$here/../../../app/Vocab/" "$W/stage/"
python3 "$here/patch.py" "$W/stage"; cp "$here/Lab.swift" "$W/stage/"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"
cd "$W/pkg"
D='platform=macOS,variant=Mac Catalyst'
nice xcodebuild build-for-testing -jobs 4 -scheme Vocab -destination "$D" -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/log.txt" 2>&1 || { grep "error:" "$W/log.txt" | sort -u | head -20; exit 1; }
R=$(ls -t "$W"/dd/Build/Products/*.xctestrun | head -1)
for p in today,beside,same line,big own,one; do n=${p%%,*}; mkdir -p "$W/home-$n"
  TEST_RUNNER_CFFIXED_USER_HOME="$W/home-$n" TEST_RUNNER_SHOT_OUT="$W/out" TEST_RUNNER_KINDS=$p nice xcodebuild test-without-building -xctestrun "$R" -destination "$D" \
    -derivedDataPath "$W/dd-$n" > "$W/$n.log" 2>&1 && echo "$p drawn" || echo "$p failed" & done; wait
cd "$W/out"; for f in *.png; do cwebp -quiet -q 90 "$f" -o "$here/img/$(basename "$f" .png).webp" & done; wait
