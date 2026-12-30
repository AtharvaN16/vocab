# Vocab design rules

Taste rules for any UI or motion change in `app/`. Each one comes from a correction the user made; the comment under it holds the date and their words. Component-level decisions (exact sizes, timings, tokens) live in [docs/adr/](docs/adr/README.md); these rules apply across components.

Rules marked **(checked)** are enforced by `python3 scripts/design_check.py` in CI.

## Surfaces

- **Surfaces separate by a grey fill step from `Theme`, never by a drop shadow or a stroke.** Raised keys keep only a faint shadow. Exception: word cards (deck, word page, search sheet) also cast a soft dark shadow, on top of the grey step. The only strokes are `Theme.outline` on unsaved-word and AI-suggestion pills, the faint hairline on the island search box, and the white ring on every flag.
  Why: the user doesn't like drop shadows, and outlines read as UI-kit chrome.
  <!-- 2026-12-24, search sheet card: "give it a drop shadow because we are using drop shadow in a lot of places"; 2026-11-20: "I don't like drop shadows particularly"; 2026-11-24: "reduce the drop shadow intensity from the raised buttons"; 2026-12-03: "Remove the stroked frame you have put around the motifs"; 2026-12-07/08: "remove stroke"; island surface "Black with a full hairline: 👎"; 2026-12-25, flags: "give these flags like a white stroke" -->

- **Buttons and pills are opaque, solid fills: nothing behind them shows through, and no gradients.** Tints go through `Theme.solidTint(_:opacity:darkOpacity:)`, never a raw `.opacity()` fill.
  Exception: the grey circular keys at the top of the deck, the word page and the quiz are transparent white (`Theme.film`), so a glow colours them. `Theme.keyFilm(_:on:)` sets the strength, so on their own page they are the same grey as a solid key. Only plain page or light may be behind such a key; where text or cards pass behind, it stays solid. One exception: on the word page the cards go on under ✕ and Edit, and only their text fades before it gets there (ADR 0062).
  Why: a translucent fill shifts with whatever moves behind it (a card, the fog), and a gradient on a control reads as a defect. White film does not hide text, but over light a solid grey key looks like a dark hole.
  <!-- 2026-12-29, circular keys: "instead of using grey color for the fill should we use transparency values so that we get the same ink value but against the background so when we have stuff like the glow effect or anything else uh it will look much better"; then "build it for the top buttons"; 2026-11-24: "don't keep the transparency value low. So we will have opaque buttons but the same look"; "the header buttons should not be see through"; 2026-12-02: "I don't think that the background behind it should be visible"; 2026-12-09: "they seem to have some kind of gradient. Why are they not like completely solid colours?" -->

- **No divider lines between rows or sections; separate with space.** (checked: no `Divider()`)
  Why: structure comes from spacing and ink; rules add chrome.
  <!-- 2026-11-20: "Don't add the line divider"; "Remove line dividers between the items"; 2026-11-23: ruled dividers rated 😡 -->

- **Anything inside or beside a rounded container shares its corner geometry.** Corner buttons sit concentric with the container's corner (inset so the gap is even all round), and inner shapes take the outer radius minus the inset.
  Why: mismatched radii make nested shapes look misaligned.
  <!-- 2026-11-20: "closer to the edge of the sheet so that the circles are like concentric"; "the ask ai and voice buttons are too high and not near the edge of the rounded corner"; 2026-12-07: "match the tab corner to the box corner"; 2026-12-08: "the bottom right go button needs to have some margin, it is on the edge" -->

- **Buttons are capsules. Rounded rectangles are only for rows, cards, and keys attached to a card,** which mirror the card's corners (16pt).
  Why: keys attached to a card echo the card's shape; everywhere else a capsule is the button shape.
  <!-- 2026-11-20: "make all the rectangualr buttons rounded pill in the app"; "use rounded rectangle to mirror the corners of the card"; 2026-11-21: "keep the bookmark and delete in card button roundd rectangle" -->

- **Icons are filled: the `.fill` SF Symbol wherever one exists, and the app's own glyphs (bookmark, pencil) drawn solid through `FilledIcon`. Line-only symbols (X, chevrons, plus, pencil, search) use `Theme.glyphWeight` (heavy) so they sit at the same visual weight.** The outline circle of an unselected check stays an outline, because it shows state.
  Why: mixing filled and stroked icons looks inconsistent; the chunky filled set reads friendlier (Sudoku language study, docs/explorations/sudoku-parts.html).
  <!-- 2026-11-23: "the words icon is just stroke whereas the hearts icon is filled. So we will just use stroke icons instead of filled"; "Use a filled icon for the pronunciation speaker"; 2026-12-20 reversed: "I think we need fill icons" -->

## Color

- **The app is dark only. Every colour is defined in `Theme.swift` and designed and checked on the dark page; there is no light mode to tune.** (checked: ratchet on raw colour literals outside `Theme.swift`; ADR 0026)
  Why: the app relies on glows and shimmer that only work as light on dark, and keeping a light mode meant tuning and checking everything twice.
  <!-- 2026-12-10/11: "let us completely remove light mode from our app because our app relies too much on glows and shimmer effects... it is like double code"; "let us remove light mode from the app". Earlier light-mode contrast complaints: 2026-12-01, 12-02 -->

- **Colour only carries meaning: red for destructive actions, grade colours, progress and success on hold-to-add, the user-chosen accent, section motifs, and related words on the older word pages (navy similar, clay opposite, ochre same root; the pile has plain grey tiles; deep when saved, dim when new). Everything else is tinted grey.**
  Why: the app is monochrome, so colour on a harmless action reads as danger.
  <!-- 2026-11-20: "I want it to be tainted in grey, not red. It is not a destructive action. Use your common sense."; 2026-12-26, related words: "Maybe we can also make use of some colors"; "if we had to tone down the color, what are our options for this card?"; "Navy, clay with all words" -->

## Typography

- **Hierarchy comes from the ink tiers (`ink`…`ink5`) and size. Categories never get coloured labels or pills, and a label never shares the headword's ink.**
  Why: one ink gave no hierarchy; coloured category pills were removed.
  <!-- 2026-11-20: "we need multiple neutrals for ink, currently all text is one shade of ink, there is no herarchy"; "Remove the colored pills from the word type... get hierarchy from Just want weight and size"; 2026-11-24: "I don't like that the label is the same colour as the word" -->

- **SF Pro only. SF Pro Rounded or Mono only as a mild variant; never serif.** (checked: no `.serif` or custom fonts)
  Why: serif reads as off-brand.
  <!-- 2026-11-20: "just use 1 single typeaface in the app"; 2026-11-23: every New York option rated 😡 -->

- **Headwords, definitions and sentences display with a capital first letter,** on the deck, the word page and everywhere else.
  Why: lowercase dictionary forms look like raw data.
  <!-- 2026-11-25: "for word use capital 1st letter"; "Use capital first letter even in the word deck"; "make sure that definitions or example sentences also always begin with a capital" -->

- **Placeholders, empty states and skeletons use the same size as the content they stand in for, in `ink4` or `ink5`.**
  Why: a smaller placeholder reads as a different element and jumps when the content arrives.
  <!-- 2026-11-25: "Why is no opposite word added so small to text size?"; "The opposite words empty text is still smaller"; "for the empty state text, use a very faint colour"; 2026-12-02: "18 pixel for the definitions as well as examples as well as any empty state placeholders" -->

## Spacing & layout

- **Generous whitespace, one thing per screen. Leaving most of the screen empty is fine.**
  Why: the user wants to show one thing at a time instead of populating the page.
  <!-- 2026-11-20: "make the Ai text area airy, with more white space"; 2026-11-25: "make the word detail page more breathable"; 2026-12-02: "the short words leaving most of the screen empty is fine because we just want to show 1 thing at a time"; 2026-12-07: "I want there to be a lot of empty space" -->

- **Every full-screen layer (fog, dim, glow, sweep, fade) runs through both the top and bottom safe areas.**
  Why: an uncovered strip reads as a broken band or "a big rectangular block".
  <!-- 2026-11-23: "the bottom safe area is a different color"; "It is not covered by the blur"; 2026-12-01: "You need to account for the bottom safe area... It is now just a big rectangular block"; 2026-12-08: "the ai sweep animations... need to also cover the top and bottom safe areas" -->

- **A state change never moves or resizes its neighbours.** Reserve space for the widest state, pin button rows to their place, and give containers a fixed or minimum height so they don't follow their content.
  Why: content that jumps reads as a bug.
  <!-- 2026-11-25: "I don't think the bottom pill should change its width between pages"; 2026-12-03: "It feels like the word title jumped"; 2026-12-07: "this search box needs to have like a minimal height so it should not move up and down"; 2026-12-09: "I don't want the pills to move"; "the place holder... jumps"; "this button row is not pinned to its place" -->

## Motion

Use the Emil Kowalski animation skills (`emil:animate`, `emil:choreograph`) for any motion work.

- **Children move with their container. Nothing inside a moving sheet, row or pill gets its own animation, timing or transition.** Attach overlays such as fades to the container, not the screen.
  Why: an element with its own timing "does not look good"; it reads as a separate object.
  <!-- 2026-11-20: "the title of the row appears to animate on its own and not part of the row"; "the text dictionary is not animating with the pill"; 2026-12-01: "it appears to have its own animation timings so it does not look good"; "the elements are acting as their own entities"; "the bottom fade remains in position while the bottom sheet moves upwards" -->

- **A header never cuts off what scrolls.** The content goes on under it to the edge of the screen, and only text gets faint there, so it does not run into the title (Collections, word page).
  Why: a fade or a plain strip under the header reads as a separate section of the page.
  <!-- 2026-12-30, word page: "I don't want a harsh fade in the header"; "take the collections page for example, it has a top here but when you scroll you can still see items underneath it"; "even with long fade I feel like the top part of the screen is being sectioned off" -->

- **Fades, veils and glows end in an eased falloff (smoothstep, as in t2s_reader's TopFade/BottomFade). Two fades never meet in a visible line.**
  Why: linear masks and stacked fades leave hard edges.
  <!-- 2026-11-20: "the top viel has a sharp cut-off"; 2026-12-01: "Don't have a harsh cutoff for the fade"; 2026-12-02: "2 different fades causing a hard line"; 2026-12-07: "sharp dark cutoff below the search field"; 2026-12-09: "Why is there a harsh cutoff for the open glow?" -->

- **Swaps never double-expose or brighten suddenly.** The outgoing element clears as the incoming one arrives, and a veil, dim or blur fades in step with the element it depends on.
  Why: ghosting and flashes read as broken motion.
  <!-- 2026-11-20: "The outgoing card does not fade quickly which causes kind of a ghosting"; "the incoming card becomes full bright... a flash effect"; "like a flashbang"; 2026-11-25: "there is ghosting now"; 2026-12-07: "it has some ghosing"; 2026-12-09: "there is a descrenable moment when the blur clears" -->

- **Selection and toggle state changes instantly; checkmarks never animate.**
  Why: animating a frequent, direct action feels sluggish.
  <!-- 2026-11-20: "the deselect animation for the check mark should be instant"; 2026-11-21: "the checkmark and deselect in collections should be instant, don't animate it" -->

- **Gestures are snappy (about 0.3s springs) and mirrored in both directions. AI moments, delight moments and dims are slow and gentle, and AI gets a deliberate delay before its answer.** Only motion that repeats under the finger or keyboard gets trimmed for speed.
  Why: snappy gestures feel responsive; slow, gentle pacing makes the app feel premium, and the delay makes AI look like it is working.
  <!-- 2026-11-20: "I like that it is snappy"; 2026-12-02: "we want it to be slow and gentle to make it feel more premium and also mostly for AI we need to add some sort of false delay"; 2026-12-09: "our taste is slow, intention, premium" -->

- **No spinners. Loading shows as a shimmer, pulse, skeleton or blur.** (checked: ratchet on `ProgressView`)
  Why: a spinner reads as generic system waiting.
  <!-- 2026-11-20: "remove the loader, and make use for blur and fade better"; 2026-12-01: "while writing, I don't want the spinning ring" -->

## Interaction

- **Haptics fire when a gesture crosses its commit threshold, while a hold fills, and when a card of the word page lifts and lands. Never during scrolling.**
  Why: the haptic tells the user the card can be released, or that a card they tapped has weight; haptics while scrolling are noise.
  <!-- 2026-11-20: "when the swipe threshold is achieved, use a haptech feedback to indicate that the card can be released"; "I want fll haptics as the pill is filling"; 2026-12-01: "Can you remove the haptics while scrolling in edit mode?"; 2026-12-29: lift and landing approved with ADR 0058 -->

- **Drag-to-reorder starts only after a long press. The handle is a small, faded dot grip, not three bars.**
  Why: an instant drag was "too easy" and triggered by accident.
  <!-- 2026-11-20: "make the drag handle like the dot-based drag handle instead of like the 3 bar drag handle"; 2026-11-24: "small drag handles... less weight and faded"; 2026-12-01: "add a bit of a delay to the drag... any other place where we have the drag handles... it is too easier so wait for a longer press" -->

- **Glyph buttons keep a hit area of at least 44 × 44pt, even when the glyph is small or has no frame.**
  Why: small, unframed glyphs were hard to hit.
  <!-- 2026-11-24: "the drag handle touch area should be good"; 2026-11-25: "The touch area should be improved even if we don't actually show it"; "the touch area of the X is very small"; 2026-12-01: "Increase the touch area of the drag handles" -->

- **Reuse the existing part before making a variant:** sheets (`BottomSheet`), the fog (`Backdrop`), pills, drag handles, toasts, number styles, placeholder copy, staggers.
  Why: "for consistency sake".
  <!-- 2026-11-20: "I already have a sheet design and T2S reader. You can just use that"; "we can use the same modal which appears when we click new collection"; 2026-11-24: "use the drag handles that we use in the collection rows"; 2026-12-03: "for consistency sake, we will just follow the ones that we have in the word details page" -->

- **Options the user didn't choose disappear; they are not dimmed.**
  Why: one thing at a time.
  <!-- 2026-11-20: "Once a suggested question is clicked, the other questions should just disappear and not stay on the screen"; 2026-12-08: "if the text field in ask ai screen is filled don't show the sugested questions"; 2026-12-09: "instead of dimming the other options just simply hide them" -->

## Copy

- **Labels are short, plain words. No subtitle or explanatory sentence under a title.**
  Why: extra words are clutter.
  <!-- 2026-11-20: "Remove the subtext below save to"; 2026-11-21: "just say delete"; 2026-11-23: "Don't use remember it, just say mnemonic. And instead of origin, just etymology"; 2026-11-24: "just use normal labels like definitions, similar words"; 2026-12-01: "I don't think we need a subtitle below the sheet title"; 2026-12-02: "We don't need a sentence explaining it" -->

- **AI text never uses the first person. A failure is a short, specific toast (for example "Couldn't find origin"), never a raw word like "Unknown".**
  Why: the AI is part of the app, not a character, and failures need plain copy.
  <!-- 2026-12-02: "it should not probably reply in first person"; "It should be a better UX copy than that"; 2026-12-09: "use toast and use simple ux copy not so long" -->
