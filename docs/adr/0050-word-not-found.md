# 0050. Search: a missing word can be looked up

- Status: Accepted
- Date: 2026-12-28
- Code: `LookUp.swift` (`LookUp`, `LookUpPrompt`, `LinesIn`, `LineByLine`), `WordSheet.swift` (`SearchWordStage.lookUp`, `reply`, `arrive`, `fail`, `landQuietly`), `Wiktionary.lacks`, `Wiktionary.found(status:)`, `SearchPick.missing`, `MenuView.licensesPage`

## Context

The search card ended in "Not in Wiktionary, so it can't be added yet": a dead end that named a source the user does not need to know. It came after the 1.6 s wait and the white landing light that belong to a found word, and a lost connection showed the same text. The user compared three ways for the definition to arrive in `docs/explorations/look-up-definition.html` (Light, Only the text, Search again) and picked "Only the text".

## Decisions

### Words

- **"Word not found. Look up the definition."** with **Look up** as the left key. Ask AI comes back in that place only when there is a definition.
- **No screen names Wiktionary, except one Licenses page in Settings, About.** The licence of the definitions (CC BY-SA 4.0) requires a credit and a note that text was changed, so it cannot go away.
- **A lost connection and a silent dictionary say so.** Only an answer of 404 or 400 means that the word is missing. Look up is then a second try at the dictionary.

### What Look up does

- **The AI answers first, and the dictionary has the last word on spelling.** If the AI gives another word, that word must be in the dictionary, and the card is made from the dictionary's entry with "closest to ..." at its foot. If the AI says people do use the word as typed, its own sentence becomes the definition.
- **Without an AI, or when it fails, the phone's spelling suggestions are tried,** three at most, each confirmed by the dictionary. So a misspelling is solved without AI.
- **A written definition is saved as checked** (`pronunciationsChecked`, no tags), or the backfill would ask the dictionary for the missing word again and again.

### Motion

- **A missing word does not wait.** The 1.6 s and the light are for a found word. While the user types, `Wiktionary.lacks` asks for the same word beside the suggestions; if the answer is there at the tap, the sheet opens at its full size with the sentence on the card. If not, the card says Searching and grows without bounce and without light as soon as the answer is there, but not before the sheet has come up (0.6 s).
- **Only the text moves.** The sentence goes in 0.16 s, "Looking up..." shimmers in its place, and the definition comes in line by line (0.45 s each, 8 pt, 6 pt of blur, 0.06 s and less apart). Card, title and sheet stay still.
- **"Looking up..." stays for 0.7 s at least,** or a quick answer makes it flash.
- **The left key is a state of its own** (`LeftKey`), because its text no longer follows from whether the card has landed. It ignores a tap while its text changes: 0.35 s after Look up, or a double tap would hit Cancel and close the sheet, and until the card is at rest after that.
- **The line renderer is removed when the text is in,** so that the resting card is drawn like every other card and the link to a root word works.
- **Reduce Motion:** crossfades only.

## Consequences

- One more request to the dictionary for each pause in typing.
- The path of a found word is unchanged in time and look.
- Words of another language say "Word not found." without Look up; the translate mode has its own closest word ([0036](0036-words-in-other-languages.md)).
