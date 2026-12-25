# Ask AI for the closest word in translate mode

Status: approved by the user and built on 2026-12-25. What was built is in ADR 0036; two points changed while building: the first suggestion whose meaning the dictionary confirms wins (not simply the first one found), and a card without a word keeps a grey "+ Add", like every card without a word.

## Why

In translate mode a word without a dictionary match is a dead end: "No dictionary match" and a grey "+ Add". It hits literary words most. Of 20 literary English words, Korean had no translation for 15, Spanish and German for 3, French for 2. All 20 common words had one in every language.

## What happens

1. The dictionary has no match. "No dictionary match" shows as today, and in the same moment "+ Add" becomes a lilac "Ask AI" with the sparkle. Same place, same size.
2. A tap opens the normal card with "Searching".
3. The AI suggests up to three words with a short meaning. The app looks them up in the dictionary, in order, and uses the first one it finds.
4. The card shows that word with its article and its own dictionary meaning. The small line at the bottom says "closest to insouciant".
5. "+ Add" on the card saves it like any other word.

It works in both halves. Typing a new letter turns the pill back into "+ Add".

## When it does not work

| Case | Result |
|---|---|
| None of the suggestions is in the dictionary | The card says "No close match found". No "+ Add". |
| No connection | "No connection" as today, no "Ask AI" |
| No AI on the phone (no key, no Apple Intelligence, or Templates chosen) | The box stays as it is today |
| The AI fails or is busy | The card says so in one short line |

## Approaches

- **AI suggests, the dictionary makes the card (chosen).** The word is real, and the article, examples and synonyms come from the dictionary when it has them. Phrases often find nothing.
- **The AI writes the full card.** Covers phrases, but nothing checks it.
- **Dictionary synonyms without AI.** Tested: a word for 14 of 47 misses, several of them wrong ("ineffable" gave "taboo").

## Test, 2026-12-25

25 words and phrases without a match (21 English, 4 foreign), one run each, graded by Claude against the dictionary meaning.

| | Good | Loose | Wrong | Nothing found |
|---|---|---|---|---|
| Groq gpt-oss-20b | 15 | 6 | 1 | 3 |
| Apple on-device, same prompt | 3 | 7 | 5 | 10 |
| Apple on-device, prompt with an example line | 6 | 8 | 4 | 7 |

The first two rows were graded without the model names, the third was not. Both models answer in about 1 s. Groq used about 940 tokens a question, and this key allows 10 questions a minute.

## How it is built

- `Engine.resolve` picks the AI, so the order in Settings stays: own key, Apple, none.
- `Keep` gets one more case for "Ask AI", and `AddPill` one more face in `Theme.aiKey` / `Theme.aiKeyInk`.
- A new `ClosestWordPrompt` with the line format `word | meaning`, like `FindWordPrompt`, with one example line per language.
- `SearchPick` says that its word must be asked for. `SearchWordStage.loadForeign` then asks, looks up and builds the same `ForeignEntry`.
- The AI's short meaning only chooses which dictionary meaning is shown (`hint`). It is never shown itself: the first meaning of 불가사의 is a number, not "mystery".
- Unit tests for the prompt parser, the choice of the first word that exists, and the pill states. App tests use a fake AI, never the Groq quota.
- ADR 0036 changes in the same commit: it says "No AI for the translation itself".

## Not included

Cards written only by AI, more than one suggestion on the card, AI for words that do have a match.
