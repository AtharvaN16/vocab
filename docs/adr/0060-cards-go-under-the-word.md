# 0060. Word page: the cards go under the word

- Status: Partly replaced by [0062](0062-word-in-the-light.md) on the same day: the cards stay solid up to the edge of the screen, and `TopVeil` is gone. The text that is painted over, the level band and the paint 10 pt inside the card still hold, with new distances.
- Date: 2026-12-30
- Code: `PileTrack.swift` (`PileEdge.words`, `band`, `reaches`, `PileTrack.smallPose`, `frontPose`), `WordPile.swift` (`WordsGo`, `SmallWordsGo`, `FrontWordsGo`, `TopVeil`), `EasedFade.smooth`
- Tests: `WordPileTests` (`theTextOfACardGoesBeforeTheCardReachesTheWord`, `atRestNoTextIsFadedAndNoOpenCardIsCovered`, `aCardHasAllItsTextBackBeforeItIsOpen`, `theTextOfTheCardBesideStaysAwayUntilTheCardIsAtTheEdge`, `aTappedCardStartsWhereTheSmallCardIs`)

## Context

Since [0053](0053-pile-long-fade.md) the pile went away in a long fade below the word. The area of the word and the buttons stayed plain page, so the user still saw it as a separate section: "even with long fade I feel like the top part of the screen is being sectioned off." From the six ways in `docs/explorations/pile-top-edge.html` the user now picked Under the word.

## Decisions

- **The text of a card goes first, the grey card goes on.** Text is whole from 30 pt below the top of the pile and gone 26 pt above it, which is 2 pt under the pronunciation line (`PileEdge.wordsClear`, `wordsGone`). The empty card moves on under the word.
- **The card itself gets lost near the buttons.** `TopVeil` is plain page in the status bar and fades out to 10 pt below the top of the pile (`PileEdge.end`), about 185 pt on the iPhone 11 Pro. It has one size: at rest nothing is under it, and an open card starts below it.
- **The text is painted over in the card's grey, not masked.** A mask costs an extra drawing pass for each card in every frame of a scroll. The paint is one gradient, and only the cards that reach the word have it. It also covers the soft pictures ([0049](0049-soft-pictures.md)), which have their text baked in.
- **The band is level on the page, also on a leaning card.** The gradient's two ends are turned back by the card's lean (`PileEdge.band`).
- **The paint stays 10 pt inside the card** (`PileEdge.inset`), so it never draws an edge on a card that is out of focus.
- **An opening card gets its text back by 70 percent of the lift.** The card beside it gets it back only from 60 to 95 percent, when it is at the side edge. Before that its label showed faintly under the word for some frames.
- **A card you swiped to needs 20 pt to the top of the pile,** not 60 (`PileEdge.clear`). There is no long fade there now.

## Consequences

- There is always a faint card behind the word. That is what the user picked.
- The pronunciation line can stand on card grey. Its weakest grey goes from about 5.4 to 1 to about 4.9 to 1. No text of a card is ever behind it, and the fog still covers the pile while the voice plays ([0021](0021-pronunciation.md)).
- A card adds at most 2 of 255 grey levels behind the clear round keys ([0056](0056-clear-top-keys.md)).
- The graphics work on the phone is not measured.

The fade at the bottom of the screen and the way both fades leave for an open card stay as in 0053.
