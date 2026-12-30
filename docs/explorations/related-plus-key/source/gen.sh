#!/bin/sh
# Draws the parts of the related-word plus key from a changed copy of the app's code. app/ is not changed. No window, simulator or phone.
# $1 = work folder, $2 = part: "stills" or the pile index of the Related card.
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:-$(mktemp -d)}; P=${2:-stills}; mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/stage" "$W/out-$P"
cp "$here/Package.swift" "$W/pkg/"; cp "$here/Shots.swift" "$W/pkg/Tests/VocabTests/"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$here/../../../../app/Vocab/" "$W/stage/"
python3 "$here/patch.py" "$W/stage"; cp "$here/Lab.swift" "$W/stage/"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"
cd "$W/pkg"; D='platform=macOS,variant=Mac Catalyst'
xcodebuild build-for-testing -scheme Vocab -destination "$D" -derivedDataPath "$W/dd" COMPILER_INDEX_STORE_ENABLE=NO > "$W/build.log" 2>&1 || { grep "error:" "$W/build.log" | sort -u | head; exit 1; }
R=$(ls -t "$W"/dd/Build/Products/*.xctestrun | head -1); mkdir -p "$W/home"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_FILM_OUT="$W/out-$P" TEST_RUNNER_PART=$P xcodebuild test-without-building -xctestrun "$R" -destination "$D" \
  -derivedDataPath "$W/dd-run" -only-testing:VocabTests/Shots > "$W/run-$P.log" 2>&1 && echo "$P drawn" || { echo "$P failed"; grep -E "error|failed|Issue" "$W/run-$P.log" | head; }
