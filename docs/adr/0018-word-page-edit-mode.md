# 0018. Word page edit mode and Write with AI

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/WordDetailView.swift`

## Context

The word page has an edit mode where definitions and examples become cards the user can edit, reorder, delete or write with AI. Entering and leaving it must not visibly re-render the page.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Word page edit mode

- **Editors work from a snapshot until the first change.** Tapping Edit snapshots the page as shown (`word.curate(tags:)`) with ids that stay put while editing; the first change turns the snapshot into the word's own curated list, which is then the only source. Re-curating on each render would mint new ids and break reorder/rewrite state. (`WordDetailView.snapshot`, `WordDetailView.editList`, `WordDetailView.mutate`)
- **Done dips the page, it doesn't morph.** Done (and with Reduce Motion, Edit too) fades the page out and back via `swapFade` instead of animating one layout into the other. Edit without Reduce Motion animates in place: the cards grow out of the sections. (`WordDetailView.swapFade`, `WordDetailView.toggleEditing`)
- **A snapshot still covers Done's layout change.** `editStill` holds a UIKit `snapshotView(afterScreenUpdates: false)` of the edit page (the render server's copy, cheap, nothing redrawn) laid over the page while it switches underneath, then fades. (`WordDetailView.editStill`, `EditStill`)
- **Edit mode's bar is only Done.** Reading: ✕ left, Ask AI (sparkle) then Edit (pencil, dimmed with nothing to edit) right. Editing: only Done (an accent word pill, like Save) with "Edit" centred. Changes save as they're made, so there's nothing for ✕ to cancel, and closing the page from inside edit mode was too easy; ✕ returns with Done. (`WordDetailView.topBar`)
- **Typing turns the bar into Cancel and Save.** While a new word/sentence is typed or one rewritten, the top bar's faces crossfade to Cancel and Save, so the entry field itself carries no buttons. (`WordDetailView.topBar`)
- **Ask AI and Edit are one bar face.** The two 36pt grey circles (matching ✕) leave together for Done or Cancel/Save, so neither waits on the other's transition. (`WordDetailView.topBar`)
- **The edit title is inset 92pt.** The centred "Edit" title is padded 92pt each side so it stays clear of the word pills (Done, Cancel, Save). (`WordDetailView.topBar`)
- **Any change clears a pending Undo.** An Undo's snapshot would restore over newer work, so Edit, Done, saves, rewrites, links and every mutation clear it first; only a removal that offers its own Undo keeps it (`keepUndo`). (`WordDetailView.toggleEditing`, `WordDetailView.mutate`, `WordDetailView.link`)
- **Done covers its layout change with a still.** Animating Done reflowed every section from card to screen-tall page at once with edit rows fading over reading text; the first frame took 46ms on the iPhone 11 Pro (two dropped frames). Dipping the page out instead left it blank ~120ms: a blink. So a still of the edit page covers the change: the page switches under it unanimated; once the heavy layout has been drawn the still fades (0.12s) as the reading page comes into focus from a blur (0.25s, 40ms behind). Nothing slides, nothing drops while moving, the page is never blank. (`WordDetailView.toggleEditing`)
- **Done's still waits four display frames.** One for the change itself and more for the page's re-measure once the bottom bar's strip comes back; frames, not a timed sleep, so the fade can't start mid-stall (`DisplayFrames`). (`WordDetailView.toggleEditing`)
- **Empty edit cards share one rhythm.** The empty Origin card puts its buttons 50pt under the note (18 + 32) and ends 16pt under them, as Definitions' and Examples' empty cards do. (`WordDetailView.originView`)
- **Relation card foot.** Add and Write with AI sit on their own row 40pt under the pills (24 + the column's 16); same-root words have no Add (Write with AI writes them with the origin); hidden while typing since Save/Cancel are in the bar. Under an origin with no same-root words the gap is 32pt (8 + the origin's 24), as under a definition's last row. (`WordDetailView.pills`)
- **`mutate` adopts the snapshot and drops Undo.** The first change turns the snapshot into the word's curated list; any change drops a pending Undo, whose snapshot would wipe it; `keepUndo` is only for a removal about to offer its own. (`WordDetailView.mutate`, `WordDetailView.removing`)
- **Undo restores everything a removal touched.** The "Removed “label”" toast's Undo puts back this word's details, definitions/examples and origin, and the other word's details (its link back), as they stood; labels over 24 characters are cut to 22 + …. (`WordDetailView.removing`)
- **Edit rows use 18pt medium.** Definitions, examples, the origin, their fields and empty notes are smaller than the page type in edit mode so a list and its controls fit. (`WordDetailView.editFont`)
- **Field plates reach back to the margin.** A rewrite field's raised plate reaches back over the grip to the page margin (−32pt), as Add's does; with no grip it reaches 12pt past the text so the text doesn't sit on the plate's edge. (`WordDetailView.editRow`)
- **Multi-line fields treat return as submit.** A `TextField(axis: .vertical)` puts return into the text rather than firing onSubmit, so a newline is stripped and treated as Done. (`WordDetailView.entryField`)
- **The scroll doesn't clip.** A lifted row's plate reaches past the page margin, so `scrollClipDisabled()`; the fade mask (outset 32pt horizontally) still cuts top and bottom. (`WordDetailView.pageStack`, `PageFadeMask`)
- **Edit mode's fades run to the screen edges.** Up through the bar and status bar and down through the home indicator strip, so cards run on to both edges rather than stopping at a blank band. (`WordDetailView.pageStack`, `PageFadeMask`)
- **Bar titles fade instead of truncating.** The edit-mode bar title is one centred line; if it's too long it starts at the leading edge and fades out at the trailing one (28pt) rather than ending in an ellipsis. (`BarTitle`)
- **Edit cards.** Behind each section (and each of Synonyms and Antonyms): soft white in light mode, a step over the page in dark, 28pt continuous corners. They reach 16pt into the page margin so text, grips and pills stay put; 22pt over the label, 16pt under the last buttons; never under 200pt tall. Off, they add nothing. (`EditCard`)
- **Edit card fills leave fast.** On Done the card fill fades in 0.12s, before the layout settles, so the reading page isn't seen through a shrinking card; it comes in on 0.25s. (`EditCard`)
- **Edit cards move as one object.** `geometryGroup()` makes a card's label, rows and fill move together when a card above grows or shrinks, rather than each finding its own way. (`EditCard`)
- **An empty section reads "No examples yet. Generate an example or add your own".** Picked in docs/explorations/inline-generate-v4.html (dashed underline). Generate fills the section in place with AI; add opens edit mode with that section's field ready and the keyboard up, as its Add pill would leave it. This supersedes the earlier "No examples yet, generate" sentence. (`WordDetailView.emptyReadingSection(_:target:)`, `WordDetailView.addOwn(_:)`)
- **The origin's empty sentence offers no "add your own".** Edit mode has no field for writing an origin by hand, so an add link would open edit mode with nothing to type into. (`WordDetailView.emptyReadingSection(_:target:)`)
- **The empty-section sentence has two tap targets with dashed underlines.** The sentence is in the faintest ink; "Generate" and "add" are `.inkAction` with a fine dashed `.ink5` underline, each its own tap target. This replaces the earlier rule that the whole sentence is one button with the verb in `.ink3`. Working, it reads "Generating examples…", pulsing; failed, "Couldn't generate any. Try again or add your own." (`InlineGenerate`)
- **The inline actions' dashed underline is drawn, 1.5 pt thick, 4.5 pt below the baseline, in `.ink5`.** A custom `TextRenderer` (`InlineActions`) draws it under each `DashedRun` and pulses the `PulsingRun` working text through its animatable opacity. (`InlineActions`)

### Write with AI

- **A Generate is spent only when nothing different is left to try.** After a failure, lists retry on the cloud model; Origin's one different retry is retelling the dictionary history, so once that fails (or there is no history) Origin is marked spent and its failure shows with no retry action. (`WordDetailView.aiSpent`, `WordDetailView.writeWithAI`)
- **AI-suggested synonyms/antonyms wait for Done.** In edit mode Write with AI's words are held in `suggested`, shown with a sparkle and a faint tint, and can be removed; Done adds the survivors as user-added words in the same animation as Done. Reading (no Done), they go straight into the list. (`WordDetailView.suggested`, `WordDetailView.keepSuggestions`, `WordDetailView.writeWithAI`)
- **AI-written sentences stream in like Ask AI's answers.** New definition/example rows store seconds into their stream (`written`) and a character-to-word map, drive `WordHighlight.elapsed`, and drop both once fully in (plain text looks the same). (`WordDetailView.written`, `WordHighlight`)
- **Sentences are generated, words and origins are found.** Definitions and examples say "generate"; synonyms/antonyms say "find" and the origin "look it up", because those aren't made up. (`WordDetailView.emptyReadingSection`, `WordDetailView.failure`)
- **A new row's pencil and trash follow its words.** While its sentence streams in a new row's tools wait, then come in with the words' own move but smaller: 4pt up, 2pt blur, starting halfway through the last word's entrance. (`WordDetailView.editRow`, `WordDetailView.writeIn`)
- **Write with AI routing.** Lists ask the AI selected for Ask; a retry after a failure asks the cloud model, which knows more. Origin always asks the cloud model; its retry, when there's a dictionary history, only retells that history (`OriginPrompt.retellInstructions`), needing no memory of the word. Without a cloud key everything stays with the selected AI. (`WordDetailView.writeWithAI`)
- **AI-written rows stream in.** Instead of appearing all at once after the wait, as Ask AI's answers do (`StreamingAnswer`): the row opens its space first (`change`), then its words come in 20ms apart, each rising 6pt out of a 5pt blur over Ask AI's duration (cubic ease-out). The next sentence follows 120ms after this one's last word starts. Pencil and trash start halfway through the last word's entrance so the row lands as one wave, rising 4pt from a 2pt blur over 0.35s (strong ease-out). The animation driving `elapsed` is linear because the renderer applies each word's easing. Reduce Motion: rows just fade in. (`WordDetailView.writeIn`, `WordHighlight`)
- **AI-suggested words deal in left to right.** New words arrive one at a time, 70ms apart, each blurring in as a pill does (`soft` on `move`), so the row fills left to right; if Done is tapped meanwhile the rest stay out. Reduce Motion adds them together. (`WordDetailView.dealIn`)
- **Suggestions hand over in Done's motion.** Clearing `suggested` in the same animation as Done lets the marked pills hand over to plain ones rather than vanishing for a frame. (`WordDetailView.keepSuggestions`)
- **Letter marks stream with the first word.** In streamed rows a glyph past the word map's end counts as the last word, and a letter mark's few glyphs ("(a)") come in with the first. (`WordHighlight.words`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
