S=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad
R=$(ls -t $S/dd/Build/Products/*.xctestrun | head -1); n=$1; shift; mkdir -p $S/home$n; cd $S/pkg
TEST_RUNNER_CFFIXED_USER_HOME=$S/home$n TEST_RUNNER_PART="$PART" xcodebuild test-without-building -xctestrun "$R" -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath $S/dd$n "$@" > $S/part$n.log 2>&1
grep -E "✘|REACH|FRAMES|Test run with|TEST EXECUTE" $S/part$n.log | cut -c1-220 | head
