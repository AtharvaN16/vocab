#!/bin/sh
# All pages in one picture, for a quick look: sheet.sh <work folder>
cd "${1:?work folder}/out" && ffmpeg -y -loglevel error -i row.png -i path.png -i phone.png -i steps.png -filter_complex "[0]scale=480:-1[a];[1]scale=480:-1[b];[2]scale=480:-1[c];[3]scale=480:-1[d];[a][b][c][d]hstack=4" ../four.png && ffmpeg -y -loglevel error -i try.png -i works.png -i after.png -filter_complex "[0]scale=480:-1[a];[1]scale=480:-1[b];[2]scale=480:-1[c];[a][b][c]hstack=3" ../three.png
