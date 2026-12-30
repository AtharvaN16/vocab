# enc.sh <folder with the frames> <output folder> <crf> <height>: all versions of one thing side by side in one film
C="scale=-2:${4:-1624}:in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709:flags=lanczos+accurate_rnd+full_chroma_int,format=yuv420p"
O="-c:v libx264 -preset medium -crf ${3:-20} -g 4 -bf 0 -pix_fmt yuv420p -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv -movflags +faststart"
ffmpeg -v error -y -framerate 60 -i "$1/deck-now/%04d.jpg" -framerate 60 -i "$1/deck-text/%04d.jpg" -filter_complex "[0][1]hstack=2,$C" $O "$2/deck.mp4" &
ffmpeg -v error -y -framerate 60 -i "$1/side-now/%04d.jpg" -framerate 60 -i "$1/side-thin/%04d.jpg" -framerate 60 -i "$1/side-hint/%04d.jpg" -filter_complex "[0][1][2]hstack=3,$C" $O "$2/side.mp4" &
wait
