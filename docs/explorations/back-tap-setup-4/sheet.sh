#!/bin/sh
# All moments in one picture, for a quick look: sheet.sh <work folder>
cd "${1:?work folder}/out" && ffmpeg -y -loglevel error -i rest.png -i one.png -i answer.png -i settings.png -i on.png -filter_complex "[0]scale=400:-1[a];[1]scale=400:-1[b];[2]scale=400:-1[c];[3]scale=400:-1[d];[4]scale=400:-1[e];[a][b][c][d][e]hstack=5" ../five.png
