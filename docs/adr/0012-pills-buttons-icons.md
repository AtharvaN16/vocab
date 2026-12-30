# 0012. Pills, buttons, icons, sparkle and toasts

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/AISparkle.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/Icons.swift`, `app/Vocab/SearchKey.swift`, `app/Vocab/Toast.swift`, `app/Vocab/WordDetailView.swift`, `app/Vocab/WordPills.swift`

## Context

Small controls follow the app's visual rules: neutral tinted greys, colour only for destructive actions (with a few named exceptions, such as the purple AI sparkle), outline icons, and pills for buttons.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Word pills

- **`WordPill` is nonisolated.** The placeholder `Image(size:label:)` drawing closure can run on SwiftUI's asynchronous renderer off the main actor, so the sizing helpers it calls must not be main-actor isolated. (`WordPill`)
- **Example pills are always sized for "Added".** The pill's footprint is reserved in the answer text, so sizing it for its longest label means the line never reflows when Add becomes Added. (`WordPill.size(for:)`)
- **Pills are an inline placeholder plus an overlaid button.** SwiftUI `Text` can't host interactive views, so each pill reserves its place in the answer as a sized `Image` placeholder tagged with the `PillTag` text attribute (so it wraps like a word), and `PillOverlay` finds those runs in the laid-out text and positions real `Button`s over them. (`WordPill.placeholder(_:)`, `PillOverlay`)
- **Zoom sources use a rounded rectangle for a capsule.** `matchedTransitionSource` only clips to rounded rectangles, so a pill's source is a RoundedRectangle with radius height/2. (`WordDetailView.pills`)
- **Only the × removes an edit-mode pill.** A 44×44pt touch area around the 11pt glyph removes it; the rest of the pill does nothing so a stray tap never takes a word away. The touch area overlaps the pill's padding (negative padding of the slack) rather than widening it, keeping the glyph 8pt from the word and 14pt from the edge. (`WordDetailView.removablePill`, `WordDetailView.removeSlack`)
- **Dashed means not yet in the list.** The Add pill's field has a dashed outline: a word still being written, not one in the list yet. (`WordDetailView.newWordPill`)
- **The page's main button keeps its size.** The next button stays at `Theme.pillFont` / 56pt; only the word pills shrank (15pt in a 44pt capsule). (`WordDetailView.bottomBar`, `BigPill`)
- **Suggested pills are tinted.** A faint 5% ink tint over the outline marks AI suggestions as not yet yours. (`WordDetailView.suggestedPill`)
- **Flow rows centre items vertically,** so plain words line up with the pills beside them. (`FlowLayout.placeSubviews`)
- **Ask's inline add pills are the word page's add pill, scaled down.** They reuse `HoldToAdd`'s look (a dull grey capsule led by a small raised round key with a plus; once added it fills like a saved word) scaled to sit in the answer's 20 pt text, so an unsaved word looks the same in an answer as on a word page. (`WordPill`, `PillFace`)
- **Inline pills are the word page's 44 pt pill and 28 pt key at about 0.73.** Height 32 pt, key 22 pt, label 16 pt semibold, so the pill fits the answer's 20 pt line; change them with the word page's pill, not alone. (`WordPill.height`, `WordPill.button`, `WordPill.labelSize`)
- **An added word pill keeps its footprint; the label centres in it.** When the key folds away the pill doesn't shrink to the word, because its width is reserved in the laid-out answer and shrinking would reflow the text around it. (`WordPill.size(for:)`, `PillFace.body`)
- **The pill placeholder sits 9 pt below the baseline.** `baselineOffset(-9)` centres the 32 pt pill on the capitals of the answer's 20 pt text rather than on its baseline. Change it with the answer size or pill height. (`WordPill.placeholder(_:)`)
- **An inline pill's key stays sunk while its card is being made.** Pressed or generating, the raised key is down, so the pill reads as busy until the card lands; added, the key folds away (scale 0.4, blur 2 pt, Reduce Motion only fades) and the pill fills `Theme.control` with the word in ink instead of `quietControl` / ink3. (`PillFace`)

### Raised key

- **The raised key's shadow is tight and neutral, never a coloured glow.** Two small black shadows (radius 0.5 / y 1 and radius 1.5 / y 2) give the key its lift. A coloured glow was rejected: the key stays neutral, in line with the app's rule that colour is reserved for destructive actions. (`RaisedFace`)
- **The key's drop shadow is light: 0.08 in light mode, 0.35 in dark.** It used to be 0.14 / 0.6; that cast a pool on the page. The key should lift off the page, not cast a pool. (`RaisedFace.drop`)
- **Word page navigation uses raised keys.** Back and next are `RaisedButtonStyle` keys, like New collection and Done in the collection sheets. (`WordDetailView.bottomBar`)
- **A coloured key goes flat by fading a solid fill over its gradient.** Swapping `fill.gradient` for `fill` on press doesn't animate; overlaying the flat fill and animating its opacity (with the edge highlight and shadows fading out) lets the press spring. (`AccentKeyFace.body`)

### Icons

- **The trash is SF `trash.fill` everywhere; the edit glyph is a Hugeicons path, MIT licensed.** The hand-drawn trash is gone, so every delete and remove key shows the same icon. `EditIcon` is Hugeicons' "Edit 03" (stroke rounded), from `@hugeicons/core-free-icons` 4.4.0 under the MIT licence, copied from its 24 x 24 SVG; stroke it with `EditIcon.style(_:)`. (`EditIcon`)
- **The Edit pencil is Hugeicons', sized to ✕.** A 16pt Hugeicons pencil stroked at 1.8 matches the 15pt bold ✕ beside it. (`WordDetailView.topBar`, `EditIcon`)
- **Row pencil/trash are bare glyphs with big targets.** 16pt, in the grip's faint ink, no circle, with a 48×48pt touch area so they're easy to hit without looking; the pencil's left edge sits on the text's edge (−16pt) with its target reaching past. (`WordDetailView.rowIcon`, `WordDetailView.editRow`)

### Toast

- **A toast is a white square in the centre of the screen (2026-12-24).** 152pt, `Theme.cardShape`, `Color.ink` fill: a 40pt mark, then the words. The mark says what happened (`checkmark`, `trash.fill`, `xmark`, `exclamationmark`), the quiet first line is the verb and the full-ink line the name. The user picked Square over a small card and a one-line box, and White over eight other neutrals (docs/explorations/center-toast.html). It has no button: Undo is a plain word, a tap anywhere on the toast takes the change back (2026-12-29; before, only the word did and the rest closed the toast), and on a removal it takes the verb's line (the trash already says it); "Added to" keeps its line, because the name alone would read as the thing added. Longer messages wrap to three lines in the same square. With Undo the square is 168pt and Undo sits 14pt under the message, more than the 10pt between the mark and the message, so it reads as an action and not as a last line of the message (2026-12-29; it was 1pt). (`Toast`, `ToastView`)
- **The card pull has a second shape: a small box at the top (2026-12-30).** Until 2026-12-24 every toast looked like this. The user asked for it back there, because a pull ends with the card in the middle of the screen and the square covers it. `Color.ink` fill, `Theme.cardActionShape`, 44pt high, a 14pt check, 8pt under the safe area, one line with "…" at the end. It is never wider than the page title may be, 80pt from each side of the screen (215pt on a 375pt phone), so a long name does not cover the two round keys. It drops in from above on the spring of the square (0.35s, bounce 0.12) and leaves the same way (0.3s, no bounce); its opacity is quick (0.12s), so the title does not show through. A tap or a swipe up closes it. Only one shape is up at a time. (`Toast.Form`, `ToastPill`, `ToastDrop`, [ADR 0061](0061-card-pull-landing.md))
- **The toast grows in and leaves faster than it came.** Scale 0.92 and an 8pt blur settle on a spring (0.35s, bounce 0.12) and leave on a quicker one (0.2s, no bounce). Opacity runs ahead on a strong ease-out (0.18s in, 0.2s out), so the page never shows through the words. With Reduce Motion it only fades. A tap closes a toast without Undo early. (`ToastMotion`)
- **One box that stays mounted.** `Toaster.shown` drives the motion and the box is never removed, so a toast that arrives while the last one is leaving turns the same box around from where it is. A new view per toast put two boxes on top of each other in the same spot. A second toast while one is up swaps the words in place and restarts the hold. (`Toaster.show`, `ToastLayer`)
- **The toast sits in the middle of what the keyboard leaves free.** `ToastLayer` ignores the container's safe area but not the keyboard's. (`ToastLayer`)
- **Toasts float in their own window.** One shared `Toaster` serves the deck, the word page and Ask, and draws in a clear passthrough window above the app's window (level normal + 1, shown only while a toast is up). Touches pass through everywhere except the toast's own frame, and there too while it arrives (0.35s) and from the moment it starts leaving (`Toaster.takesTouches`), so Undo and tap still work. The window copies the app's status-bar visibility and style. No screen carries a toast layer in its own view tree any more: on the deck every in-tree position either never redrew or froze the counter word list (2026-12-22). A toast also shows above sheets and the word page. (`Toaster.shared`, `ToastWindow`)
- **An undo toast holds 4s, or 10s under VoiceOver.** A plain toast holds 1.8s; one with Undo holds 4s so there is time to tap it, and 10s when VoiceOver is running because reaching the Undo action by swiping takes longer. (`Toaster.show(_:after:undo:)`)
- **Undo is offered as the toast's accessibility action.** The toast combines its children into one VoiceOver element, which swallows the Undo button as a separate element, so `accessibilityActions` re-exposes Undo on the toast itself. Removing the action leaves VoiceOver users no way to undo. A plain VoiceOver double tap only closes the toast, so nobody undoes by accident. (`ToastView.body`)

### AI sparkle

- **The AI's mark is the "Classic" four-point sparkle, coloured like the word page motifs.** Its sides are arcs cut in from the corners of its square (picked in docs/explorations/ai-sparkle-picker.html). It is filled the `SectionMotif` way: violet, light at the top left to deep at the bottom right, lifted toward white in dark mode. The points reach 87.5% of `size`, so a size about a fifth larger than the text beside it matches a glyph's ink. `pulsing` dims and restores it (0.7 s, to 0.4) while the AI works and stays still under Reduce Motion; `muted` draws it flat in faint ink for marks that only say "the AI wrote this". (`AISparkle`)
- **The sparkle runs in the AI lilac,** E0DBF0 to 8677B4 (the app is dark only, ADR 0026). Until 2026-12-10 it was a pinker violet (B488F2 to 62259F, dark E8D5FF to 9D6EDD), replaced when Lilac became the one AI colour (see ADR 0018). (`AISparkle.sweep`, `Theme.aiGlow`)
- **Inline in text, the sparkle is a 20 pt template image.** Set inside a line with `Text(Image)` it takes the text's foreground style; 20 pt is about a fifth over 22 pt text's letters, the same sizing rule as `size`. (`AISparkle.glyph`)
- **AI work pulses one way (2026-12-11).** While AI is working, the sparkle and the quiz card's skeleton share one pulse: opacity to 0.4 and back, 0.7s each way, ease-in-out, repeating; paused under Reduce Motion. The skeleton had its own copy pulsing to 0.45. (`WorkingPulse`, `AISparkle`, `QuizSkeleton`)
- **Greyed-out is drawn in solid greys, never see-through (2026-12-11).** A disabled control keeps an opaque fill and swaps to fainter ink instead of dropping its opacity, so nothing behind shows through: the unavailable menu row keeps `Theme.row` with its icon and title in `ink4` and its trailing text in `ink5`; Add with nothing to add is a `Theme.control` capsule with `ink4` text and icon; the toast's quiet line and Undo are `Theme.toastInk2`. (`MenuRow.disabled`, `WordSheet.actions`, `AddKeyFace`, `ToastView`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
