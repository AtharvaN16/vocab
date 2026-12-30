S=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad
bash $S/sync4.sh || exit 1
cd $S/pkg; xcodebuild build-for-testing -scheme Vocab -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath $S/dd COMPILER_INDEX_STORE_ENABLE=NO > $S/build.log 2>&1 || { grep -n "error:" $S/build.log | sort -u | head -20; exit 1; }
