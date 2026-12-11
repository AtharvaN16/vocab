# Rune loop renderer

Renders the 12 s, 30 fps, 720×900 glow loop with Metal (MPS blurs, Oklab mixing).
`keys.json` holds the keyframes; `render.swift` reads it and writes raw RGBA frames to stdout.

```sh
swiftc -O -o render render.swift
# Glow (final look)
SOFT=7 BLOOM=0.2 CA=0.4 FRINGE=0.45 SPEC=0.9 ./render keys.json video | \
  ffmpeg -f rawvideo -pix_fmt rgba -s 720x900 -r 30 -i - -c:v libx264 -g 1 -crf 19 -pix_fmt yuv420p glow.mp4
# Lilac: add `lilac` after `video`
# Single frames: replace `video` with comma-separated seconds, e.g. 0.4,3.6,8.6
```

Settings: `SOFT` edge blur floor, `BLOOM` light spill, `FRINGE` edge-line strength (1 = full),
`CA` colour fringing, `SPEC` lit-edge strength, `HUE`/`SPREAD` lilac hue centre and width (293/26).

`reference.mp4` is the Pinterest reference ("MOTION | COLORS"). It is someone else's work: do not commit or publish it.
Rendered videos live in `../rune-icons/rune-loop-*.mp4`; the page is `../rune-motion.html`.
