S=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad; cd $S/lab; D=/Users/atharvanayak/Developer/Vocab_Model/docs/explorations/word-page-more
C="scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709:flags=accurate_rnd+full_chroma_int,format=yuv420p"
O="-c:v libx264 -preset medium -crf 21 -g 6 -bf 0 -pix_fmt yuv420p -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv -movflags +faststart"
for a in "$@"; do if [ $a = marks ]; then ffmpeg -v error -y -framerate 60 -i marks-now/%04d.jpg -framerate 60 -i marks-new/%04d.jpg -framerate 60 -i glass/%04d.jpg -filter_complex "[2]pad=360:1624:0:0:black[g];[0][1][g]hstack=3,$C" $O $D/$a.mp4
else ffmpeg -v error -y -framerate 60 -i $a-now/%04d.jpg -framerate 60 -i $a-new/%04d.jpg -filter_complex "[0][1]hstack=2,$C" $O $D/$a.mp4; fi; done
