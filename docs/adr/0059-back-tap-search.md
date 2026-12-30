# 0059. Back Tap: search a word from any app

- Status: Accepted, not yet tried over other apps on a phone
- Date: 2026-12-30
- Code: `app/Vocab/QuickIntents.swift`, `app/Vocab/QuickSearch.swift`, `app/Vocab/QuickCard.swift`, `app/Vocab/LaterWords.swift`, `app/Vocab/Arrivals.swift`

## Context

A reader meets a word in another app. A double tap on the back of the iPhone should ask for the word, show its meaning and save it, without leaving that app. iOS lets a Back Tap run a shortcut and nothing else. An app can neither switch it on nor open its page in Settings.

## Decisions

- **One gesture, one action: double tap, type the word.** No triple tap, no screenshot, no clipboard. (`QuickSearchIntent`)
- **The answer is an App Intents snippet over the other app.** The panel, its glass and the two keys belong to iOS. The content is ours: app icon, word, meaning as the big text, and an arrow into Rune. (`QuickCard`)
- **The meaning comes in line by line,** 0.16 s after the card, with the app's own `LinesIn` values. This is a second drawing of the same snippet by `reload()`. A corrected name comes first and the meaning 0.08 s later. Reduce Motion shows all lines together. (`LinesInTurn`)
- **Grey lines after 0.3 s, and then for at least 0.7 s.** A shorter wait would flash. After 8 s without an answer the card says "No connection". (`QuickSearch.finish`)
- **One line per message, no second line.** "Word not found" offers Look up, which finds the closest word. "No connection" keeps Add.
- **Add without a connection keeps the word.** It waits in `UserDefaults`, and Rune looks it up and saves it the next time it is opened. No database change. (`LaterWords`)
- **Add is offered only for a word that is found and not saved yet.** (`QuickSearch.canAdd`)
- **Every refresh stops when the card is done or closed.** `reload()` opens a snippet again when it is not visible, so a late refresh would bring a closed card back. (`QuickSearch.end`)

## Consequences

The user sets the double tap once in Settings > Accessibility > Touch > Back Tap. The same action is in Shortcuts, Spotlight and Siri without any setup. `-quickCard <word>` shows the card from the open app in Debug.
