# 0040. Saving a word: one message, the new word on the deck, a saved word opens

- Status: Accepted
- Date: 2026-12-24
- Code: `Toaster.added`, `Toaster.alreadyAdded`, `Toaster.clearUndo`, `Word.save`, `Word.keep`, `SearchWordStage.openOwned`, `SearchView.kept`, `DeckView.keepPlace`, `DeckPlace`

## Context

A word could be saved in five places, with four different answers: "Added to Literary", "Added “la luz”" with Undo, "Word added", and nothing at all from Ask AI. After a save the deck moved by one card and showed neither the old nor the new word. A saved word that was looked up again gave a card with a dead "Saved" key. The user agreed to one way of saving (2026-12-24, `docs/explorations/ia-flows.html`).

## Decisions

- **Every save says "Added to" and the place, with Undo.** The search card, the split box, Ask AI, the AI pick sheet and the synonyms on the word page all call `Toaster.added`. The place is the picked collection, or else All words or the language.
- **Undo takes back exactly what the save did.** A new word is deleted. A second meaning that was added to a foreign word is removed, and the word stays. A synonym's word goes, and the list on the page returns to what it was.
- **A word that was already there gives "Already in All words", without Undo.** Undo would delete a word that this save did not make.
- **On the word page the message waits until the word is saved.** It used to appear at once, but Undo needs a word to remove, and the place is known only then. The tick and the haptic still come at once.
- **A pending Undo ends when its word may be in use:** a word page, Ask AI, Study or Save to opens. This also stops a message that is still waiting to appear.
- **After a save from search, the deck shows the new word,** if the open deck contains it. Undo returns the deck to the card it showed before.
- **Any other added or removed word leaves the deck on its card.** `keepPlace` finds the card again when the number of words changes, so a synonym saved from the page, or a restored backup, does not move the deck.
- **A saved word opens its own page.** In the split box a tap on the answer or on "Saved" opens it. The search card shows "Open" in place of "Saved". Cards that belong to a word page or to Ask AI keep "Saved", because they already sit on top of a page.

## Consequences

Adding a word that exists to a collection from the deck is not a save, so its message has no Undo.
