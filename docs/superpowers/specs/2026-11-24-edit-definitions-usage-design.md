# Edit definitions and usage on the word page

## Why

Wiktionary often returns definitions that are too complicated or simply not needed, and
they crowd the word page. The user wants to trim a word down to the meanings they care
about, write their own, and have an AI write plain ones.

## Goals

- **Edit** works on the **Definitions** and **Usage** pages, not only Similar words.
- In edit mode you can **remove** any definition or usage example.
- You can **add your own definition** by typing it.
- **Write with AI**, at the very end of the definitions list, adds short, plain-English definitions.
- **Drag handles** reorder definitions, and separately reorder usage examples.
- What you keep is what the word shows everywhere: the page, the deck card and the study card.
  The definition at the top of your list is the card's definition.

## Non-goals

- Adding your own usage examples. Not asked for, and easy to add later.
- A "reset to dictionary" button. The data model keeps the way open (see below).
- Editing Notes, Linked words, or the word itself.

## Anti-goals

- Trimmed Wiktionary definitions must not quietly come back, for example after a refetch
  or a change in the ranking.
- Editing must not make the page more crowded than the clutter it removes.

## Approaches

1. **Edit in place (chosen).** Edit turns the page itself into a scrolling list in smaller
   type, with a remove button and a drag handle on each row. It matches how Edit already
   works on Similar words, and you never leave the page.
2. **Edit in a sheet.** A tall sheet with a standard iOS list. Quicker to build and
   roomier, but it takes you off the page and behaves differently from Similar words.

The user chose 1.

For storage, a curated list was chosen over recording deletions and positions as changes on
top of Wiktionary's list, which would break whenever Wiktionary or the ranking changes.

## Design

**Data (builder's call, approved as the approach).** `Word` gets an optional curated list,
nil until the first edit:

- definitions: each with an id, its text, and its part of speech (empty for ones you wrote
  or the AI wrote)
- examples: each with an id, its text, and the id of the definition it belongs to

The first edit takes a snapshot of what the page shows right now: the ranked top definitions,
each with its first example. From then on, the curated list is the only source for that
word. `Word.senses` (Wiktionary) stays untouched underneath, so a reset can be added later.

One accessor on `Word` returns the definitions to show, using the curated list when there is
one and the ranking otherwise. Everything that currently calls `SenseRanker.primary(word.senses, …)`
for a saved word (deck card, study card, word page, explainer facts) goes through it. Adding
an optional property is a lightweight SwiftData migration.

**Usage keeps its letters.** Each example still ends with its definition's "(a)", "(b)",
lettered by that definition's current position. Reordering usage changes the order the
examples appear in, not which definition they belong to. Removing a definition removes its
examples too. If every example is removed, the Usage page goes away, as it does today when
there are none.

**Edit mode on Definitions and Usage.**
- The Edit button is enabled on these two pages as well as Similar words.
- The page turns into a scrolling list in smaller type than the 32 pt page type (about
  20 pt semibold), so several rows plus the add and AI rows fit. The peek at the bottom
  already fades away while editing.
- Each row has a grey × on the left that removes it, like the remove × on Similar words
  pills (grey, not red, to match), and a drag handle (`line.3.horizontal`, faint ink) on the
  right. Dragging the handle moves the row with the finger, and the others make room.
- Definitions only: an outlined "Add a definition" row turns into a multi-line field, and
  return adds what you typed at the end. Then the **Write with AI** row, last of all.
- Every change saves immediately; Done just leaves edit mode.

**Write with AI.** It uses the engine selected for Ask (on-device Apple model or Groq). It
asks for up to two short, plain-English definitions of the word that differ from the ones
already listed, with no part-of-speech labels or quotes. They're added at the end as
ordinary rows you can keep, move or remove. While it works, the row shows a loading state;
on failure it says so in the row and can be tapped again.

## Constraints

- SwiftUI and SwiftData, in `WordDetailView.swift`, `Models.swift` and the call sites above.
- Motion follows the app's taste: blur and opacity, ~0.3s springs, nothing bouncy on rows.
- Colour only for destructive actions. Removing is grey here, to match Similar words.
- After each change, build and install on the phone, without a simulator unless the user agrees.

## Left to the builder

- How the drag reorder is made (for example a plain `List` with `.onMove` in active edit
  mode, styled to the page, or a custom drag on the handle).
- The exact AI prompt and how the reply is parsed.
- Row spacing and the field's look, within the page's existing type scale.
