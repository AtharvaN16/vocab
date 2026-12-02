# Edit a collection's words

2026-12-01 · Mock-ups: `docs/explorations/collection-edit-sheet-v5.html` (look **a**), earlier rounds v1–v4.

## Why

Inside All words, Favorites or one of the user's own collections, there's no way to tidy the words: no reordering, no removing several at once, no choice of order. This adds an edit sheet for all of that.

## Goals

- An edit button in the deck's top bar whenever a scope (All words, Favorites, a user collection) is open.
- A sheet listing the scope's words, where the user can:
  - drag rows to reorder,
  - pick a sort (Custom order, Newest first, Oldest first, A to Z),
  - tap rows to select several (with Select all), then **Remove** them from the collection or **Delete** them from the app.
- The chosen order is the order of the cards in that scope's deck.

## Non-goals

- Study order: it stays by due date.
- The home deck: it stays newest first.
- Undo for Remove: there isn't one. The word stays in the library and can be saved to the collection again.
- Editing collection names or colours here: that stays in Edit collections.

## Anti-goals

- No per-row remove or delete buttons. The user selects first, then acts at the bottom.
- Remove and Delete must not look equally important. Only Delete is red.

## Approaches considered (sort vs drag)

- **A. Sort is a setting, and dragging switches it to Custom.** *Chosen.* The sort sticks as words are added, and dragging never fights the sort.
- B. Sort buttons are one-off actions that rewrite a single order. Rejected: the sort doesn't hold for new words.
- C. Drag handles only show under Custom. Rejected: you'd have to switch to Custom just to move one word.

## Design (as decided)

**Header button.** An outline pencil sits on the right of the deck's top bar whenever a scope is open, mirroring the back chevron: unframed, with a 44 pt target. It's hidden during study, because the study bar replaces the top bar. Tapping it opens a `.large` bottom sheet.

**Sheet header.** It uses the standard `SheetHeader`:
- Left: ✕ to close. There's no Done button, because every change applies at once.
- Title: "Edit Favorites", "Edit All words", or the collection's name.
- Second line: the current sort (e.g. "Newest first"), or "3 selected" while something is selected.
- Right, nothing selected: a round sort button (outline `arrow.up.arrow.down`) that opens a menu of the four sorts, with a tick on the current one.
- Right, while something is selected: "Select all" (or "Deselect all" once everything is selected) takes the sort button's place.

**Rows.**
- Rows look like the ones in Edit collections: `Theme.row` plate, 16 pt corners, about 60 pt tall, 8 pt apart.
- Each row is a six-dot grip, then the word. There's nothing on the trailing edge.
- Tapping a row toggles its selection. A selected row fills with `Theme.highlight` and shows an ink checkmark at the trailing edge.
- Dragging the grip reorders as in Edit collections: the row follows the finger 1:1, the others slide aside, and there's a tick on each slot change.
- Dropping a row under a sort other than Custom switches the sort to Custom, starting from the order on screen.
- VoiceOver gets Move up and Move down actions.

**Bottom area.**
- It sits over the sheet's bottom fade, the same one the other sheets use.
- With nothing selected, it shows quiet ink3 text: "Tap to select".
- With something selected, two pills sit side by side in the centre, sized to their labels (look **a**):
  - **× Remove**: ink text on `Theme.control`.
  - **Delete**: trash glyph and red text on a red tint at 14%.
- In All words there's only **Delete**.
- The pills appear and disappear with a blur replace.

**Remove.** It's immediate, with no confirmation. The words leave the collection and the list animates them out. The selection clears.

**Delete from the app.**
- It asks first, using the existing `sheetConfirm` card: "Delete “lambent”?" or "Delete 3 words?", with the message "They're removed from every collection, with their study history." and the button **Delete**.
- On confirm it calls `context.delete` on each word, then `save()`.
- The checkbox from an earlier round is dropped, because Delete is now its own button.

**Order storage.**
- Each `WordCollection` gets two new fields:
  - `sortKey: String`, defaulting to newest.
  - `wordOrder: [String]`, the custom order as word texts, which are unique.
- All words keeps the same two values in `UserDefaults`, because it isn't a real collection.
- `DeckScope.words(from:)` applies the scope's sort:
  - **Custom:** words in `wordOrder` come in that order. Words added since then go on top, newest first.
  - **Newest / Oldest:** by `createdAt`.
  - **A to Z:** localized compare.
- Removed and deleted words drop out of `wordOrder` naturally, because they're no longer in the scope.

**Empty.** If every word is removed, the sheet says "No words in Favorites" (or whichever scope it is). The deck shows its existing empty card.

## Left to the builder

- Whether to share the row-drag code with `CollectionEditor` or `ReorderList`, or copy it.
- The exact animation for rows leaving after Remove or Delete. Follow the motion taste: blur and opacity, ~0.3 s springs.
- Haptics: a selection tick when selecting, and a light impact on remove.
