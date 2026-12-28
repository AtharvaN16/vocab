#!/bin/sh
# Draws the search card from the app's own SwiftUI (no window, no simulator), puts it on the phone capture today.png,
# then builds ../word-not-found.html. patch.py changes a copy of the code; app/ is not changed. Work folder: $1, or a new temporary one.
set -e
here=$(cd "$(dirname "$0")" && pwd); app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home"
cp "$here/Package.swift" "$W/pkg/"; cp "$here/RenderTests.swift" "$W/pkg/Tests/VocabTests/"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$D/"
sed -i '' 's/^@main$//' "$D/VocabApp.swift"
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$D/Theme.swift"
python3 "$here/patch.py" "$D"
cd "$W/pkg"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_SHOT_OUT="$W/out" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
python3 "$here/build.py" "$W/out"
