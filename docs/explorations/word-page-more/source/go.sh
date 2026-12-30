S=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad; cd $S
i=0; for p in "$@"; do i=$((i+1)); PART=$p bash $S/part.sh $i "-only-testing:VocabTests/LabShots" & done; wait
