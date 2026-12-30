#!/bin/sh
# pics.sh <parts folder from gen.sh>: puts the pictures and their measures into pics.js
set -e
cd "$(dirname "$0")"; P="$1"; T=$(mktemp -d)
for n in deck-bare deck-pile page-bare page-white big small copy0 copy1 copy2 copy3 copy4 meaning; do cwebp -quiet -lossless -exact -z 7 "$P/$n.png" -o "$T/$n.webp"; done
python3 - "$P" "$T" <<'P'
import base64, json, pathlib, sys
p, t = map(pathlib.Path, sys.argv[1:]); info = json.dumps(json.loads((p / 'info.json').read_text()), separators=(',', ':'))
pics = {f.stem: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for f in sorted(t.glob('*.webp'))}
pathlib.Path('pics.js').write_text(f'/* pictures of the real app, made by gen.sh and pics.sh */\nconst INFO = {info}, PIC = {json.dumps(pics)};\n')
P
rm -r "$T"
