# App icon: card on the glow

`AppIcon.png` in `app/Vocab/Assets.xcassets/AppIcon.appiconset` is the Raidō rune (ᚱ) in white,
1.3× line weight, on the card leaning 7° over the bottom lilac glow, with the lifted top and
depth shadow, dark.

Render: concatenate `base.swift motif-shapes.swift layer-views.swift glyph-views.swift appicon.swift`
into one file, `swiftc -O` it, and run it with `GLYPH=raido` and an output folder (it writes
`AppIcon.png` and the greyscale `AppIcon-tinted.png`). Without `GLYPH=raido` it draws the earlier
asterisk rune (Hagall).

Exploration pages: `../icon-card-r2.html` (tuner, layers from `layers.swift`),
`../icon-card-improve.html` (`improve.swift`), `../icon-card-runes-phone.html` (finishes, sizes,
thickness and symbol, from `glyph-main.swift`).
