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

- **Trash and edit glyphs are Hugeicons paths, MIT licensed.** `TrashIcon` is Hugeicons' "Delete 01" and `EditIcon` is "Edit 03" (stroke rounded), from `@hugeicons/core-free-icons` 4.4.0 under the MIT licence. Their paths are copied from the 24 x 24 SVGs and scale to the frame they are given. Stroke both with `TrashIcon.style(_:)` for the icon's own round caps and joins. (`TrashIcon`, `EditIcon`)
- **Trash and edit glyphs are Hugeicons paths, MIT licensed.** `EditIcon` is Hugeicons' "Edit 03" (stroke rounded), from `@hugeicons/core-free-icons` 4.4.0 under the MIT licence, copied from its 24 x 24 SVG; stroke it with `TrashIcon.style(_:)`. (`EditIcon`)
- **The Edit pencil is Hugeicons', sized to ✕.** A 16pt Hugeicons pencil stroked at 1.8 matches the 15pt bold ✕ beside it. (`WordDetailView.topBar`, `EditIcon`)
- **Row pencil/trash are bare glyphs with big targets.** Hugeicons glyphs, 16pt, in the grip's faint ink, no circle, with a 48×48pt touch area so they're easy to hit without looking; the pencil's left edge sits on the text's edge (−16pt) with its target reaching past. (`WordDetailView.rowIcon`, `WordDetailView.editRow`)

### Toast

- **One toast at a time, dropped from the top.** A toast drops in from above the top edge out of a light blur (spring 0.35s, bounce 0.12), holds 1.8s, and leaves the way it came, quicker and with no bounce (spring 0.3s, bounce 0). A tap or an upward flick dismisses it early. A second toast while one is showing swaps the text in place and restarts the hold, so two never stack. With Reduce Motion it only fades. (`Toaster`, `ToastIn`)
- **Toasts float in their own window.** One shared `Toaster` serves the deck, the word page and Ask, and draws in a clear passthrough window above the app's window (level normal + 1, shown only while a toast is up). Touches pass through everywhere except the toast's own frame, so Undo, tap and flick still work. The window copies the app's status-bar visibility and style. No screen carries a toast layer in its own view tree any more: on the deck every in-tree position either never redrew or froze the counter word list (2026-12-22). A toast also shows above sheets and the word page. (`Toaster.shared`, `ToastWindow`)
- **The toast is inverted against the page.** It uses `Color.ink` for the fill and `Theme.page` for the text: dark in light mode, light in dark mode. (`ToastView`)
- **The toast shares the long-press row's corner.** Its background uses `Theme.cardActionShape` so it reads as one of the app's own surfaces rather than a system banner. (`ToastView`)
- **The toast host sits above the page overlay host.** `toastHost` is applied after `pageOverlayHost`, so a confirmation toast is never fogged behind what it confirms. (`DeckView.body`)
- **An undo toast holds 4s, or 10s under VoiceOver.** A plain toast holds 1.8s; one with Undo holds 4s so there is time to tap it, and 10s when VoiceOver is running because reaching the Undo action by swiping takes longer. (`Toaster.present(_:undo:delay:)`)
- **Undo is offered as the toast's accessibility action.** The toast combines its children into one VoiceOver element, which swallows the Undo button as a separate element, so `accessibilityActions` re-exposes Undo on the toast itself. Removing the action leaves VoiceOver users no way to undo. (`ToastView.body`)

### AI sparkle

- **The AI's mark is the "Classic" four-point sparkle, coloured like the word page motifs.** Its sides are arcs cut in from the corners of its square (picked in docs/explorations/ai-sparkle-picker.html). It is filled the `SectionMotif` way: violet, light at the top left to deep at the bottom right, lifted toward white in dark mode. The points reach 87.5% of `size`, so a size about a fifth larger than the text beside it matches a glyph's ink. `pulsing` dims and restores it (0.7 s, to 0.4) while the AI works and stays still under Reduce Motion; `muted` draws it flat in faint ink for marks that only say "the AI wrote this". (`AISparkle`)
- **The sparkle runs in the AI lilac,** E0DBF0 to 8677B4 (the app is dark only, ADR 0026). Until 2026-12-10 it was a pinker violet (B488F2 to 62259F, dark E8D5FF to 9D6EDD), replaced when Lilac became the one AI colour (see ADR 0018). (`AISparkle.sweep`, `Theme.aiGlow`)
- **Inline in text, the sparkle is a 20 pt template image.** Set inside a line with `Text(Image)` it takes the text's foreground style; 20 pt is about a fifth over 22 pt text's letters, the same sizing rule as `size`. (`AISparkle.glyph`)
- **AI work pulses one way (2026-12-11).** While AI is working, the sparkle and the quiz card's skeleton share one pulse: opacity to 0.4 and back, 0.7s each way, ease-in-out, repeating; paused under Reduce Motion. The skeleton had its own copy pulsing to 0.45. (`WorkingPulse`, `AISparkle`, `QuizSkeleton`)
- **Greyed-out is drawn in solid greys, never see-through (2026-12-11).** A disabled control keeps an opaque fill and swaps to fainter ink instead of dropping its opacity, so nothing behind shows through: the unavailable menu row keeps `Theme.row` with its icon and title in `ink4` and its trailing text in `ink5`; Add with nothing to add is a `Theme.control` capsule with `ink4` text and icon; the toast's Undo is the page colour mixed 30% toward the toast's ink fill, the same colour its old 70% opacity gave. (`MenuRow.disabled`, `WordSheet.actions`, `SearchWordStage.actions`, `ToastView.undoInk`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
