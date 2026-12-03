# 0010. Search sheet, Search key and dictation

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/DeckView.swift`, `app/Vocab/Dictation.swift`, `app/Vocab/SearchKey.swift`, `app/Vocab/SearchView.swift`, `app/Vocab/Wiktionary.swift`, `app/Vocab/WordSheet.swift`

## Context

Search is the deck's entry point: a sheet with a multi-line field, suggestions, an accent Search key, and on-device dictation.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Search sheet

- **Search only looks up words; everything open-ended goes through Ask AI.** The search sheet sets the typed text large in the middle with dictionary matches under it. Ask AI is always in the bottom corner; asking (the button, or swiping the sheet up) parks the sheet at the top like a deck card and opens the Ask panel under it, carrying over whatever is typed. A tapped word forms over everything as the deck card it would become (`SearchWordStage`); an AI-suggested word opens in the word sheet. (`SearchView`)
- **Corner controls sit 10 pt in.** A 44 pt control concentric with the sheet's 32 pt corners sits 32 - 22 = 10 pt from the side and bottom. (`SearchView.cornerInset`)
- **Suggestions are tagged with the query they belong to.** "No dictionary match" shows only when `suggestionsFor == trimmed`, so a stale empty list from a previous query is not read as no match. (`SearchView.suggestionsFor`, `SearchView.noMatch`)
- **Sheet dragging is off while History shows.** The history list scrolls, and a draggable sheet would steal the scroll. (`SearchView.body`, `SheetPanDisabledKey`)
- **The search field moves only on the user's own typing.** Empty, the field sits in the middle over the hint; the first letter glides it up to make room for a full list and it stays there. Late suggestions, a changing count or clearing never move it, which is why the animation is keyed on `trimmed.isEmpty` and the list keeps fixed room. (`SearchView.typing`)
- **Corner controls cancel the sheet's bottom padding.** The sheet publishes its bottom padding as `sheetBottomPadding`; content that must sit a fixed inset from the bottom edge subtracts it (Ask AI at `cornerInset`, Delete all at 14 pt). (`SearchView.typing`, `SearchView.history`)
- **The search prompt stays one line.** A vertical-axis (multi-line) `TextField` truncates its prompt to the first line. (`SearchView.field`)
- **Return in the multi-line search field is stripped and treated as submit.** A vertical-axis `TextField` puts the newline into the text instead of only calling `onSubmit`. (`SearchView.field`)
- **Suggestions update together, keyed by position, in a fixed four-row space.** Updated on every keystroke, so rows arrive together (no stagger) and a row whose word changes stays put. Once something is typed the list holds four rows' height, measured from hidden placeholder rows so it follows Dynamic Type, whatever has come back. (`SearchView.list`)
- **Search reuses the medium sheet and the deck's Ask panel, and the pick's sheet is applied after it.** Search is a `.medium` bottom sheet like Save to and swipes up into the same Ask panel as a deck card. The AI pick's word sheet modifier comes after Search's, so it stacks over Search (parked or not) and pushes it back; reordering the modifiers puts it underneath. (`DeckView.body`)
- **Only plain lookups offer Ask about it.** A word the AI suggested already carries its reason (`pick.note`), so the button only appears when there is no note. (`WordSheet.actions`)
- **Search's stage reads saved state once.** `wasSaved` is set on appear, so adding the word doesn't swap Add for Saved while the actions fade out with the card. (`SearchWordStage.wasSaved`)
- **A lookup failure is said on the card.** When Wiktionary has no entry, the message becomes the card's body so it lands now instead of the card waiting out a definition that won't come. (`SearchWordStage.load()`)
- **Search suggestions only fade (0.15s in, 0.12s out).** They change on every keystroke, so a rise or blur transition under the fingers read as the list lagging behind the typing; that option was rejected in the motion-trim exploration (docs/explorations/motion-trim.html, option d). (`AnyTransition.suggestion`)
- **Suggestions show one row per word across casings.** When a page and its capitalised twin both match ("brambles" and "Brambles", the surname's plural), typed in lowercase the lowercase page stays; typed with a capital, the first of the two (the exact match, as the API orders it) stays. (`Wiktionary.oneCasing(_:typed:)`)

### Search key

- **The 72 pt Search key is laid out at the bar's 64 pt height.** The frame is 64 pt so the deck card above keeps its height; the key overhangs 4 pt above and below. Giving it a 72 pt frame would shrink the card by 8 pt. (`DeckView.bottomBar`, `SearchKey.size`)
- **The deck's Search button is a raised square key in the user's accent.** Option d. in docs/explorations/search-key-picker-v2.html: 72 pt square with continuous 21 pt corners, lit like the hold-to-add mint key (top-lit gradient edge, darker lip, tight shadow), with a heavy 22 pt magnifying glass so it carries the bottom-right corner. (`SearchKey`)

### Dictation

- **Dictation uses Apple's speech recognizer on-device whenever supported.** `requiresOnDeviceRecognition` follows `supportsOnDeviceRecognition`, so dictation is free, private and works offline; server recognition is only the fallback on devices that can't. (`Dictation.start()`)
- **Never overwrite the transcript with an empty result.** Stopping ends the audio and the recognizer often answers with a last result that is empty (or an error with none); only non-empty text replaces `transcript`, so what was heard is kept. (`Dictation.start()`)
- **Audio tap and recognizer callbacks are built outside the main actor.** AVAudioEngine taps and SFSpeechRecognizer callbacks run on background queues, so `installTap` and `recognize` are `nonisolated static` and hop back with `Task { @MainActor in }`, rather than being main-actor closures called from a background queue. (`Dictation.installTap`, `Dictation.recognize`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
