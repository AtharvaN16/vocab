#!/bin/sh
# Takes the deck and the word page apart into pictures, from a changed copy of the app's code. No window, simulator or phone. gen.sh <work folder>; the pictures go to <work folder>/parts.
set -e
here=$(cd "$(dirname "$0")" && pwd); one="$here/../../card-entry/source"; W=${1:-$(mktemp -d)}
mkdir -p "$W/pkg/Sources/Vocab" "$W/pkg/Tests/VocabTests" "$W/parts" "$W/stage" "$W/home"
cp "$one/Package.swift" "$W/pkg/"; cp "$one/EntryShots.swift" "$here/PartsShots.swift" "$W/pkg/Tests/VocabTests/"
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' "$here/../../../../app/Vocab/" "$W/stage/"
python3 "$one/patch.py" "$W/stage"; cp "$one/Lab.swift" "$W/stage/"; python3 "$here/parts.py" "$W/stage"
rsync -rlc --delete "$W/stage/" "$W/pkg/Sources/Vocab/"
cd "$W/pkg"; D='platform=macOS,variant=Mac Catalyst'
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_FILM_OUT="$W/parts" xcodebuild test -scheme Vocab -destination "$D" -derivedDataPath "$W/dd" -only-testing:VocabTests/PartsShots COMPILER_INDEX_STORE_ENABLE=NO > "$W/build.log" 2>&1 \
  && echo done || { grep -E "error:|Fatal" "$W/build.log" | sort -u | head; exit 1; }
