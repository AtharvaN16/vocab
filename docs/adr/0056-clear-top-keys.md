# 0056. The round keys at the top are transparent white

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-29
- Code: `Theme.swift` (`Theme.keyFilm`, `Theme.film`), `WordCardStack.swift` (`WordPageStyle.keyFilm`), `IslandSearch.swift` (`CircleKey.film`), `DeckView.swift` (`topBar`, `studyTopBar`), `WordDetailView.swift` (`topBar`), `PageOpening.swift` (`OpeningGlyph`)
- Tests: `KeyFilmTests`

## Context

Every grey button was a solid fill, by the user's rule of 2026-11-24 (DESIGN.md, Surfaces). Over a glow a solid grey key looks like a dark hole. The user asked for transparency that gives the same grey on the page and takes the light when a glow is behind, and approved it for the keys at the top.

## Decisions

- **The strength comes from the page grey, not from a fixed number.** White at (key - page) / (1 - page) over the page is exactly the solid key's grey: 12.8 % on the deck, 11.3 % on the word page, 5.7 % on the quiz. If a page or key grey changes, the film follows. (`Theme.keyFilm(_:on:)`)
- **Only the grey round keys at the top of the deck, the word page and the quiz have it.** `CircleKey` stays solid unless it gets a `film`. (`CircleKey.film`)
- **Keys with text or cards behind them stay solid.** A film adds light and hides nothing, so white text behind it stays at full strength and runs into the icon. This covers Ask's mic and send, the collections page, the word list, sheets, and all pills (Cancel in the word page's bar too).
- **The quiz has its own strength.** Its page is the card grey (`QuizSurface`), so the deck's film would be too light there. Flashcards stay on the deck's page and use the deck's film. (`DeckView.studyTopBar`)
- **While the word page opens, the strength moves with the page grey.** The key stays within one grey level of the old solid key all the way. (`OpeningGlyph`)
- **The page's key drops its film when the deck has its own key back.** At the end of closing, both keys are on screen for about a frame. Two solid circles hid that; two films add up and would flash. (`OpeningGlyph.lent`)

## Consequences

Since [0062](0062-word-in-the-light.md) the solid cards of the word page pass behind ✕ and Edit, and the page has a grey light there. The text of a card is at most 17 percent of its strength at the middle of a key. This is an exception to the rule about cards behind a key; the user wants the cards to go on under the header, as on the Collections page.

At rest nothing changes. Today little light reaches these keys: the Generate light ends below them, the deck's keys fade early in the pull to Ask, and the glow in edit mode comes when the keys are already pills. The film matters for glows that are added later. A glow at full lilac strength would bring the contrast between icon and key down to about 1.7 to 1, so a new light behind the keys must stay under about 60 % (3 to 1).
