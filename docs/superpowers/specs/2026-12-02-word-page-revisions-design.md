# Word page revisions: pronunciation, Origin, Ask AI ending and UX fixes

Date: 2026-12-02. Agreed in conversation. Prototype: `docs/explorations/word-detail-ux-review.html`
(item numbers below match it).

## Intent

The word page (`app/Vocab/WordDetailView.swift`) is for native speakers who want an active, literary
vocabulary. This round adds three things the user liked in Google's AI overview of *loquacious*:
an easy pronunciation, a word origin that leads to **other words with the same root** (the part they
valued most, because it opens up a family of words), and an invitation to ask about using the word.
It also fixes UX problems from a review of the page in reading and edit mode.

## Goals

1. Pronunciation in an easy respelling ("loh-KWAY-shuhs"), shown only when the word is played.
2. A new **Origin** section written by AI, with same-root words you can add to Vocab.
3. Ask AI from the page: a pill in the top bar (revised; was an ending line).
4. Unsaved related words can be looked at, not only held to add.
5. Fewer ways to lose work or delete by accident in edit mode, and less clutter on edit rows.

## Non-goals

- Word forms (loquaciously, loquacity). Dropped: Wiktionary's family list mixes forms with loose
  relatives and has no part-of-speech labels.
- Letting short sections share a screen. Each section keeps standing about a screen tall: one thing
  at a time is intended.
- Marking AI-written definitions or examples with a sparkle once they've landed.
- Spreading section motifs to new places. Origin needs its own motif, designed separately.

## Anti-goals

- An Origin that states a wrong root with confidence. The root must come from Wiktionary, not from
  the model's memory.
- Extra labels or explanatory text on the page (see the user's "match today, minimal additions" taste).
- Any change that makes the reading page busier at rest. Pronunciation stays hidden until asked for.

## Approaches

**Origin content**
1. *AI from its own knowledge.* Simplest, but the on-device model is small and etymology is where
   small models invent things that look authoritative.
2. *Wiktionary's etymology as the source; AI rewrites it plainly and adds same-root words.*
   **Picked.** The app already fetches and saves `WordDetails.etymology` (rendered prose) for every
   opened word, so the root is real and only the relatives come from the model.
3. *Wiktionary only, via a second lookup of the root's page.* Rejected by the user: Wiktionary doesn't
   reliably list English words that share a root.

**Pronunciation respelling**
1. *Convert Wiktionary's IPA in code* (`WordDetails.ipa`, e.g. `/loʊˈkweɪʃəs/`) with a fixed
   phoneme-to-respelling table, stress from `ˈ`. **Picked:** instant, offline, free.
2. *Ask the AI for a respelling.* Rejected: costs a call per word, slower, can be wrong.

**Tapping an unsaved word**
1. *A quick-look sheet.* Dropped.
2. *Tap + adds at once, with Undo.* Dropped: doesn't help tell near-synonyms apart.
3. *Search's forming card* (`SearchWordStage` / `GenerateStage`). **Picked by the user.**

## Design

### 1 · Pronunciation (reading mode, under the word)
- At rest the header is unchanged: the word and its speaker, nothing under it.
- Tapping the word (the whole word is already the speaker's button) plays it and the respelling
  blurs in under the word (the page's `SoftFocus`-style entrance). As it plays, each syllable lights
  from faint to full ink in turn; the stressed syllable is in capitals and bold.
- **After playing it stays** until the page closes. *(Claude's call; the user didn't pick between
  stays and fades. Fading after about 2 s is the alternative and is a small change.)*
- Words with no IPA show no respelling; the voice still plays.
- Space for the line must not push the sections down when it appears: reserve it or overlay it.
  *(Builder's call which.)*
- Syllable timing: `AVSpeechSynthesizer` gives no per-syllable callbacks for one word, and the length
  isn't known up front, so syllables light in turn every 0.16 s from `didStart`. The last one holds
  until `didFinish`.

### 2 · Origin section
- A new section after Synonyms/Antonyms: label "Origin" with a motif placeholder until one is
  designed. Next-button title: "Origin".
- **Empty:** "No word origin yet." with a Write with AI button under it (see item 3).
- **Write with AI** sends a new `OriginPrompt` to the engine the user selected for Ask
  (`Engine.resolve`), passing the word, its definitions and Wiktionary's etymology text when there is
  one. It asks for: one or two plain sentences on where the word comes from (root, its meaning, the
  language), and up to six other English words that share the root, one per line. The parser drops
  the word itself and duplicates.
- **Written:** the sentences in the page type (root words in full ink), then a small faint
  "Same root" line, then the relatives as pills that behave exactly like synonym pills: saved ones are
  filled and open their page; the rest are outlined hold-to-add pills, and a tap forms their card
  (item 6).
- With no Wiktionary etymology, the AI may still write it, from the definitions only. *(Claude's call:
  better than nothing; the anti-goal is mainly protected for words that have an etymology.)*
- Same-root links are one-way. *(Claude's call.)* Adding a relative saves it and links it through
  `linksOut`, but it is not written into the other word's Origin, and there's no `namedBy`-style
  back-lookup. A word's Same-root pills come only from its own Origin. Undo restores only this page's
  list.
- Edit mode: the origin text is a row (tap to rewrite, trash to remove), and the relatives are
  removable pills, with Write with AI to write it again.
- Stored on the word, so it persists and syncs like the user's other edits. *(Builder's call where;
  note that `loadDetails` replaces `word.details` when it refetches, so it must not live anywhere that
  overwrite would wipe.)*

### 3 · Write with AI on every empty section (reading mode)
- Any empty section (Definitions, Examples, Synonyms, Antonyms, Origin) shows Write with AI under
  its empty note while reading, not only in edit mode. It runs the same generation as in edit mode.
- What it writes is saved straight away, as edit mode's definitions and examples are today. AI
  synonyms and antonyms are provisional until Done in edit mode. Outside edit mode there's no Done, so
  in reading mode they're added straight away. *(Claude's call.)*

### 4 · Ask AI in the top bar
- *Revised 2026-12-02:* no ending line. An **Ask AI** pill (purple sparkle, "Ask AI") sits in the
  centre of the top bar, between ✕ and Edit, while reading. No sentence explains it. In edit mode
  the "Edit" title takes the centre, and while a sentence is being typed Cancel and Save own the bar.
- Origin is now the last section; nothing follows it.
- Tapping opens Ask for this word with no question asked. How it opens is below.

### 5 · The page loops downward
- On the last section the Next button still shows the first section's name with a **down** chevron.
- Tapping it brings Definitions **up from below**, so the page keeps moving the same way, instead of
  scrolling back up to the top. Afterwards the page rests at the real first section; the swap must be
  invisible. *(Builder's call how: a copy of the first section after the last, then a jump without
  animation once it lands, is one way.)*
- The Back button behaves as today.

### 6 · Tapping an unsaved related word forms its card
- A tap on an unsaved synonym, antonym or same-root pill presents Search's forming card for that word:
  the deck card forms over the fog with its top definitions; Ask AI and Add under it; Back at the bottom.
- The hold on the pill still adds directly, as today.
- **Add** saves the word, sends the card up toward the deck, and links it the way the hold does today
  (`commit` in `WordDetailView`). Synonyms and antonyms are linked both ways; same-root words only
  through `linksOut` (see item 2). The pill then turns into the filled saved pill.
  Add keeps Search's collection menu.
- **Ask AI** blurs the card out and opens Ask for the *page's* word with "How is ‹tapped word›
  different from ‹page word›?" already asked. *(Claude's call, accepted.)*
- **Back** or a tap on the fog drops the card.

### 7 · Removing in edit mode
- Only a pill's × removes it, with a generous touch area around the ×; the rest of the pill does
  nothing in edit mode.
- Every removal (pills, definitions, examples, origin) shows the toast "Removed ‘x’" with **Undo**,
  which restores the item, its position and, for pills, the two-way link on the other word's card.

### 8 · Edit rows: tap to rewrite, no pencil
- *Reverted 2026-12-02:* rows look as they did before: the sentence across the full width with its
  pencil and trash under it, and the same raised-plate rewrite field. No faint plates, no tap-to-rewrite.
- *(Original proposal, superseded:)*
- The pencil goes. Each row shows grip, the sentence on a faint plate (reads as a field), and trash,
  on one line.
- Tapping the plate starts the rewrite: the plate lifts into the raised field typing uses today.
- No sparkle on AI-written rows.

### 9 · Examples grouped under their definition (edit mode)
- *Revised 2026-12-02:* with no examples yet, there are no groups; the foot shows the normal Add and
  Write with AI, as definitions do. The per-group "+ Add" lines appear once there's an example.
- Examples sit in groups under their definition's letter, shown once per group. Hand-added examples
  that have no definition (`senseID == nil`) sit in a last group with no letter.
- Each group ends with a faint "+ Add", so a new sentence belongs to that definition.
- Write with AI stays once, at the foot of the section (it already writes one example per definition).
- Reordering definitions moves their groups; examples reorder only within their group. Reading mode
  follows the same order, so letters always run (a), (b), (c).
- No "a.1 / a.2" numbering.

### Opening Ask from the word page (items 4 and 6)
*Revised 2026-12-02:* the page closes into its deck card, then the card lifts off Ask, as a swipe up
does. There's one Ask, on the deck.

- **Why not the system zoom:** its dismissal took 0.87 s to complete on the iPhone 11 Pro before
  the lift could start, so 1.3 s in all, which read as a queue.
- **How it works now** (`DeckView.closePageIntoCard`, revised again 2026-12-02 for smoothness):
  - At 0 ms, while a render-server snapshot of the page still covers the screen:
    - the cover goes with no animation;
    - Ask is built for the word and question;
    - Ask's GPU warm-up runs (`AskPanel.warm`).
  - That first frame is the heaviest (about 40 ms), and nothing is moving during it.
  - **50 ms:** the page's surface (the card's grain) shrinks onto the card at rest with
    `.spring(duration: 0.4, bounce: 0)`. Its frame and corners (40 to 28 pt) move between the two
    rectangles. The page's text rides in it, scaled and cut at the word.
  - **50 ms:** the page's text fades with `easeOut(0.15)`. Neither face is stretched into the other,
    because their layouts differ.
  - **100 ms:** the card's own face (`CardFace`, at its layout, scaled with the surface) comes in from a
    10 pt blur with `strongEaseOut(0.3)`. It sharpens as the surface lands. It is drawn at 0.001
    opacity from 0 ms, so its first draw happens in the still frames.
  - **410 ms:** landed, the ghost is the card itself; it hands over to the real card with a 0.12 s fade.
  - **330 ms:** the card lifts with the deck's spring (0.45 s) and Ask is revealed, so its opening
    questions step in with the lift, as on a swipe. The surface rides the card's offset.
  - **Measured on the iPhone 11 Pro with `-hitchLog`:** no dropped frames during the motion. Before
    this change, two or three frames dropped (33 to 36 ms), at the lift's start and as Ask's questions
    arrived.
- **From the forming card (item 6):** the card blurs out first (0.3 s), then the page closes. Ask opens
  with the comparison question already asked.
- **From a page opened off this one:** both pages close together, and Ask opens for the word whose
  page asked.
- **Reduce Motion:** the snapshot only fades (0.2 s), and the card lifts at 0.12 s.
- **Fallback:** if no snapshot can be taken, the system zoom runs, and the lift waits for `onDismiss`.

| Element | Role | Starts | Duration | Motion | Relationship |
| --- | --- | --- | --- | --- | --- |
| Page surface | Lead | 50 ms | spring 0.4 s | frame and corners shrink onto the card at rest | — |
| Page text | Support | 50 ms | 0.15 s ease-out | fades while large | Together with the shrink's start |
| Card face | Support | 100 ms | 0.3 s strong ease-out | from a 10 pt blur to sharp, opacity 0 to 1 | Crossfades with the page text; sharp as the shrink lands |
| Deck card and Ask reveal | Lead, second beat | 330 ms | spring 0.45 s | parks up; the questions step in | Overlaps the landing (about 90%) |
| Ask panel | Static | — | — | revealed | Carried: the card moves off it |

### Pronunciation voice and accent setting
- New setting in the menu, **Pronunciation: American · British**, using the same segmented control
  as Appearance. Default **American**.
- It sets the voice everywhere `Speaker` is used (`en-US` or `en-GB`) and which respelling the word
  page shows. Both voices ship with iOS. Prefer the best quality installed for that accent
  (premium, then enhanced, then the default).
- Parse both IPA lines Wiktionary gives, using the accent label on each line (`a=US`, `a=UK`/`RP`;
  a US line can carry its IPA without a label, as *loquacious* does). Store both. Today `WordDetails.ipa`
  keeps only the first, which is usually British.
- The respelling table handles both accents. The main difference is r after a vowel: *water* is
  "WAW-ter" in American and "WAW-tuh" in British.
- If a word lists only one accent, show that respelling. The voice still follows the setting.
- Saved words get both pronunciations in a one-time background refresh that **merges only the IPA
  fields**. The existing `backfillDetails` replaces `details` wholesale, which would wipe
  user-added synonyms, so it can't be reused as it is.

### Behaviour
- A sideways swipe while a field is open no longer cancels what's typed (`go()` calls `cancelTyping()`
  today). It is ignored while typing.

## Still open (defaults applied; the user can flip them)
- **Pronunciation after playing:** stays (default) or fades.
- **Sideways swipe between sections:** kept as today (default) or removed.
- **Edit-mode bar title:** "Edit" as today (default) or the word.

## Constraints
- SwiftUI, SwiftData, iOS. All type SF Pro, monochrome; colour only for destructive, plus the agreed
  exceptions (Write with AI's purple sparkle, motifs). Outline stroke icons. Motion: blur and opacity
  transitions, about 0.3 s springs, Reduce Motion falls back to fades.
- AI runs through the existing engine choice (on-device Apple model, Groq, or templates). Templates
  can't write; Write with AI fails gracefully there as it does today.
- After changes, build and run on the physical iPhone; check motion by recording; check screens
  with text fields with the keyboard up.

## Left to the builder
- Which of the 0.45 s values to share with the deck as tokens rather than copy.
- Where the Origin data is stored and its exact model shape.
- The IPA-to-respelling table, covering General American and RP symbols Wiktionary uses.
- How the pronunciation line reserves its space, and how the downward loop is implemented.
- How the forming card is hosted over the word page (`pageOverlay` is the existing way).
