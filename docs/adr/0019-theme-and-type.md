# 0019. Theme, colour and type

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/DeckView.swift`, `app/Vocab/MenuView.swift`, `app/Vocab/Theme.swift`

## Context

Colours, type and shapes live in `Theme`. The user's rules: colour only on destructive actions (with named exceptions), neutrals are tinted greys with light steps matched to dark ones, outline icons, no serif type.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Theme and colour

- **The Favorite button is Delete's tint treatment in grey, tinted with the ink.** It uses `Color.ink` at 16% rather than `.gray`, which barely shifts a light page, and it stays the same tint once favorited because the filled heart already says it. Only destructive actions get colour. (`DeckView.deleteButton`)
- **The Study button uses the user-chosen accent.** It takes the same `accentRaw` fill as the Search button it replaces inside a scope, one of the allowed exceptions to the no-colour rule. (`DeckView.bottomBar`)
- **Light surface greys are matched to dark by lightness step.** Each step between page, card and control is about as far apart in L* as its dark counterpart, so the card reads off the page and a control reads off the card in both modes; picking light greys by eye made the steps uneven. Light ramp, palest first: sheet 1.0, page 0.965, row 0.933, card 0.894, control 0.835. (`Theme`)
- **Outlines step further than fills in light mode.** A thin line needs a bigger lightness step than a fill to read, so `Theme.outline` (light 0.76) sits darker than `control` (0.835); dark mode keeps the control grey (0.16), where the step already reads. Used for outlined pills: a word not yet in Vocab, an AI suggestion. (`Theme.outline`)
- **An unsaved word's pill is opaque, half a step under control.** `quietControl` (light 0.874, dark 0.13) reads as a pill without the card showing through, which a translucent fill would allow, and is duller than a saved word's `control` fill so saved and unsaved words differ at a glance. (`Theme.quietControl`)
- **Large fills on a sheet are paler than control in light mode.** List rows, tiles and picker tracks use `Theme.row` (light 0.933) rather than `control` (0.835) so a stack of them doesn't darken the white sheet; in dark mode it equals control (0.16), where the step already reads. (`Theme.row`)
- **The example-sentence marker is a step darker than control.** `Theme.highlight` (light 0.796, dark 0.21) sits one step past `control` so the marker behind the word still reads on the card in both modes; control grey would vanish against the card. (`Theme.highlight`)
- **Controls on an edit card step up again in dark mode.** On the dark edit card (0.165), `control` (0.16) would vanish, so `cardControl` (0.22) and `cardOutline` (0.251) step up; light mode keeps the ordinary control (0.835) and outline (0.76) values. (`Theme.cardControl`, `Theme.cardOutline`)
- **Tints are flattened to one opaque colour over the page.** `solidTint` composites the tint at its opacity over the page grey per appearance, giving the look of a translucent tint without anything behind (a moving card, the fog) showing through; each of the tint's light and dark shades sits over the matching page, and `darkOpacity` can replace the opacity in dark mode. (`Theme.solidTint(_:opacity:darkOpacity:)`)
- **Dynamic colour providers are nonisolated.** UIKit resolves a `UIColor` provider on whatever thread renders, including SwiftUI's async renderer during animations; a main-actor closure traps there, so `solidTint`, `dynamic` and `dynamicHex` are `nonisolated`. (`Theme.solidTint(_:opacity:darkOpacity:)`, `Theme.dynamic`)
- **The deck's Delete red is stepped as far off the page as Favorite's grey.** Favorite's fill is ink at 16%; `deleteFill` is systemRed at 34% (27% in dark) flattened over the page, so the two keys read as one weight. Chosen as option c in `docs/explorations/delete-tint-picker.html`. Red is reserved for destructive actions. (`Theme.deleteFill`)
- **Delete's label is a deeper red than systemRed.** `deleteInk` (#C4281F light, #FF7B72 dark) keeps its contrast on the stronger `deleteFill`, where plain systemRed would wash out. (`Theme.deleteInk`)
- **Ink colours are opaque greys, not translucent black or white.** An opaque grey keeps a step reading the same on page, card and sheet; an opacity-based ink would shift with whatever surface is behind it. (`Theme.ink(light:dark:)`)
- **Hierarchy comes from the ink scale, not from weight; light tones match dark contrast per tier.** Light tones are set so each tier has about the contrast on the card that it has in dark mode: ink 15:1, ink2 10:1, ink3 5.5:1, ink4 3:1, ink5 1.8:1. Roles: ink for words and titles; ink2 for prose you read (AI answers) and the word page's section names; `inkBody` (dark 0.70, half a step under ink2) for the word page's section text (definitions, examples, origin, [0017](0017-word-detail-page.md)); ink3 for supporting text (labels, captions, counts, the card's definition); ink4 for hints, placeholders, attribution and disabled controls; ink5 for empty-state messages. (`ShapeStyle.ink`)
- **The user-chosen accent colours only the deck's main action.** It fills the Search button (or Study inside a collection) solid, a named exception to colour-only-for-destructive; each accent has its own tone per mode, with dark tones lifted so they read on black without glaring. (`Accent`)
- **Accent dark tones are muted a step, not pastel; Saffron and Chartreuse are deepened in light.** Muting keeps dark fills from glowing on black without washing them into pastels; Saffron's and Chartreuse's light tones are deepened so they show on the pale page. (`Accent.tones`)
- **An accent's glyph is whichever of white or ink contrasts more with its fill.** Chosen per accent and per mode (e.g. Saffron and Chartreuse take ink in both modes); a new accent needs the same check. (`Accent.glyphs`)
- **The accent progress gradient starts in a cream that carries some accent.** It runs from warm cream (#F4E9D4 mixed 80% into the accent) to the accent at the leading edge; a pure cream start would band against saturated accents. (`Accent.gradient`)
- **Hex colour pairs resolve in a nonisolated provider.** `dynamicHex` is nonisolated like `Theme.dynamic`: the UIColor provider can run on SwiftUI's async renderer, where a main-actor closure traps. (`dynamicHex(_:)`)
- **Collection colours avoid strong reds and persist by raw value.** The palette is bright saturated hues with no strong red, so a collection never reads as destructive (red is reserved for destructive actions); colours are stored by raw value, so reordering the cases never changes saved colours. (`CollectionColor`)
- **Accent swatches carry a faint ink edge.** A 1 pt stroke of ink at 14% so Grey, close to the row's own grey, still reads as a swatch. (`MenuView.accentPicker`)
- **Inline actions inside a sentence use `.inkAction`, halfway between ink2 and ink3.** Light 0.275, dark 0.70: half a step under a section heading's ink2, for an action set inside running text (an empty section's Generate and add), so it reads under the heading rather than at its strength. Don't round it to ink2 or ink3. (`Color.inkAction`)
- **`.inkBody` shares `.inkAction`'s grey but is its own token.** Body text and inline actions are different roles that happen to sit at the same step; separate names let either move without dragging the other. (`Color.inkBody`)

### Type and shape

- **One face throughout; hierarchy from size and the ink scale.** All text is the system face (SF Pro); definitions are set apart from the word by size and the ink steps (`.ink` to `.ink4`), not by a second face. (`Theme.wordFont`)
- **The deck card's word is 40 pt, the word page's size (user, 2026-12-29; was 44).** Its floor stays 32 pt. (`Theme.cardWordSize`, `Theme.cardWordMinScale`)
- **The card definition shrinks in step with a long word, and down to 22 pt when it is long itself.** A word at its 32 pt floor takes the definition from 30 to 24 pt, the same 40 : 30 proportion; only a definition that still does not fit goes on to 22 pt. (`Theme.cardDefinitionMinScale`)
- **Every button is a pill; rows and cards keep rounded corners.** Full-width buttons (Delete all, sheet actions) use `Theme.actionShape`, a Capsule, like every button in the app; list rows and cards use continuous rounded rectangles. (`Theme.actionShape`)
- **The deck card's action rows are small cards, not pills.** Favorite and Delete use the card's continuous corner scaled down to 16 pt, so a 56 pt row reads as a small card under the card it belongs to rather than as a pill button. (`Theme.cardActionShape`)

### Sudoku language parts (2026-12-20)

Chosen part by part in docs/explorations/sudoku-parts.html (Today vs Proposal on each screen), after the user said they liked the greys of a reference puzzle app but did not want to copy it.

- **The page is lifted off black to 0.06 and every layer moves up one 0.02 step.** Card 0.13, sheet 0.13, quietControl 0.15, control/row/outline 0.18, highlight 0.23, cardControl 0.24, cardOutline 0.271, raised keys 0.25/0.19. Black reads harsh next to the hardware's true black; the 0.02 step keeps each layer's offset from its neighbour as before, while the page-to-card step shrinks from 0.11 to 0.07, which is the softer look the user picked ("Middle"; a 0.098 page was the stronger option). `CardGrain` dark.png is re-centred on 33 (0.13) by shifting every pixel +5, and `import_portfolio_grain.py` now bakes dark at 33. (`Theme`, `CardSurface`)
- **`Theme.controlGrey` is a number** because the word sheet's lift is computed from it. (`WordSheet.lift`)
- **Ink is softer at the top: 0.88, 0.74, 0.56, 0.40, ink5 stays 0.26; inkAction and inkBody both 0.65,** halfway between ink2 and ink3 as before. Pure 0.96 on the lifted page glared; the lower tiers move less so contrast on the card stays above 4.5:1 for ink3. (`Color.ink`…)
- **Titles are heavy with tighter tracking.** Headwords (deck card, word page, word sheet), the deck and study counters and the big deck headings use `Theme.titleWeight` (.heavy) and `wordTracking` −1.1 (was bold, −0.6). The measuring code uses `Theme.titleUIWeight` so card titles still wrap and scale where they did. (`Theme.wordFont`, `CardTitle`, `WordDetailView.width(of:)`)
- **Icons are filled.** See DESIGN.md. `.fill` symbols where one exists; the custom bookmark and pencil shapes draw through `FilledIcon` (fill plus the stroke, and the pencil's ferrule line punched out with `.destinationOut`); line-only symbols on round buttons use `Theme.glyphWeight` (.heavy). The `.fill` ratchet in design_check.py is removed. (`FilledIcon`, `Theme.glyphWeight`)
- **The word page sits on its own 0.08 grey and its cards are flat** (2026-12-22). The user first asked for the word page cards to look like the deck (the deck glow, the deck's two peeking layers, the 0.06 page), then took the glow and the peek back out: word cards are flat `Theme.card` with a soft drop shadow (0.35 black, 20 pt, 10 pt down) so they lift off a page a touch lighter than the deck's (`Theme.wordPage`, 0.08). The card grain was tried and removed. (`Theme.wordPage`, `SectionCard`, `CardStack`, `WordDetailView.cardStack`)
- **Word page card titles stay small and plain** (2026-12-22). Big faded section labels (40 pt heavy with a top-to-bottom fade) and 40 pt definitions were tried and reverted: labels are 26 pt semibold `ink2` (`Theme.detailLabelFont`), 28 pt over their content, and definitions are 22 pt (`Theme.detailDefinitionFont`), as in the type hierarchy above. (`WordDetailView.sectionLabel`, `WordDetailView.big`)
- **Stack greys sit between page and card:** `stackNear` 0.13, `stackFar` 0.11, used by the deck stack (ADR 0015). They were 0.105 and 0.085 until 2026-12-24, when the user asked for more contrast against the page. `stackTray` 0.105 keeps the old grey for the collection tiles. (`Theme.stackNear`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
