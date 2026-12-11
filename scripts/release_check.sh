#!/bin/zsh
# Builds a Release app (unsigned) and checks what would ship to the App Store.
# Usage: scripts/release_check.sh   (exit code 0 = every check passed)
set -u
root=${0:A:h:h}
dd=$(mktemp -d)
trap 'rm -rf $dd' EXIT
xcodebuild -project $root/app/Vocab.xcodeproj -scheme Vocab -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath $dd CODE_SIGNING_ALLOWED=NO build > $dd/build.log 2>&1
if ! grep -q "BUILD SUCCEEDED" $dd/build.log; then
  grep -E "error:" $dd/build.log | head -20
  echo "FAIL release build"; exit 1
fi
app=$dd/Build/Products/Release-iphoneos/Vocab.app
plist=$app/Info.plist
bin=$app/Vocab
failed=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi; }

check "no Groq key in Info.plist" '[[ -z "$(/usr/libexec/PlistBuddy -c "Print :GroqAPIKey" $plist 2>/dev/null)" ]]'
check "no Groq key in the binary" '! strings -a $bin | grep -q "gsk_"'
check "export compliance declared (no non-exempt encryption)" '[[ "$(/usr/libexec/PlistBuddy -c "Print :ITSAppUsesNonExemptEncryption" $plist 2>/dev/null)" == "false" ]]'
check "privacy manifest bundled" '[[ -f $app/PrivacyInfo.xcprivacy ]]'
check "app icon set" '/usr/libexec/PlistBuddy -c "Print :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName" $plist >/dev/null 2>&1'
for flag in seedDemo seedStress forgetDetails slowNet hitchLog layerDump uiTestStore demoWord noBackfill BreakUI "Not in PoC"; do
  check "debug-only \"$flag\" not in the binary" '! strings -a $bin | grep -q -- "$flag"'
done
for url in $(grep -oE 'https://[^"]+' $root/app/Vocab/SupportLinks.swift); do
  check "$url is live" '[[ "$(curl -s -o /dev/null -w "%{http_code}" -L --max-time 15 $url)" == "200" ]]'
done
echo "info version $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' $plist) build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' $plist), name $(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' $plist)"
echo "info $(grep -c 'warning:' $dd/build.log) compiler warnings"
exit $failed
