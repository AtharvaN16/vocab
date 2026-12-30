#!/bin/sh
# Draws the texts, cards and keys of ../back-tap-look-2.html from SwiftUI, light and dark. The rest comes from the pictures of ../back-tap and ../back-tap-2.
set -e
here=$(cd "$(dirname "$0")" && pwd); one="$here/../back-tap"; app="$here/../../../app"; W=${1:-$(mktemp -d)}
D="$W/pkg/Sources/Vocab"; mkdir -p "$D" "$W/pkg/Tests/VocabTests" "$W/out" "$W/home" "$W/stage"
cp "$one/Package.swift" "$W/pkg/"; cp "$here/RenderTests.swift" "$W/pkg/Tests/VocabTests/"
rsync -a --delete --include='*.swift' --include='*.metal' --include='Assets.xcassets/***' --exclude='*' "$app/Vocab/" "$W/stage/"
sed -i '' 's/^@main$//' "$W/stage/VocabApp.swift"
sed -i '' 's/Image(paper.rawValue)/Image(paper.rawValue, bundle: .module)/; s/Image("CardGrain")/Image("CardGrain", bundle: .module)/' "$W/stage/Theme.swift"
python3 "$one/patch.py" "$W/stage"; cp "$one/Parts.swift" "$here/Parts4.swift" "$W/stage/"
rsync -rlc --delete "$W/stage/" "$D/"
cd "$W/pkg"
TEST_RUNNER_CFFIXED_USER_HOME="$W/home" TEST_RUNNER_SHOT_OUT="$W/out" TEST_RUNNER_ICON="$app/Vocab/Assets.xcassets/AppIcon.appiconset/AppIcon.png" xcodebuild test -scheme Vocab \
  -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$W/dd" > "$W/log.txt" 2>&1 || { grep -E "error:|✘" "$W/log.txt" | sort -u | head -20; exit 1; }
python3 "$here/build.py" "$W/out"
