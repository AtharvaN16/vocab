#!/bin/sh
# Packs the word pictures (top 60 % of each card, that is where the words are) into one sheet, 10 in a row: gb 0-49, au 0-39, end.
set -e
cd "$(dirname "$0")"; T=$(mktemp -d); n=0
for f in $(for i in $(seq 0 49); do echo gb-$i; done; for i in $(seq 0 39); do echo au-$i; done; echo end-0); do dwebp -quiet "img/$f.webp" -o "$T/$(printf %03d $n).png"; n=$((n+1)); done
ffmpeg -loglevel error -y -i "$T/%03d.png" -vf "format=rgba,crop=455:384:0:0,tile=10x10:color=0x00000000" -frames:v 1 "$T/sheet.png"
cwebp -quiet -q 92 -alpha_q 95 "$T/sheet.png" -o words.webp; ls -l words.webp
