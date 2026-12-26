# 0047. Word page: the Generate light runs up the card and opens the text

- Status: Accepted
- Date: 2026-12-26
- Code: `GenerateLight.swift` (`GenerateLight`, `LightWait`, `LightShow`, `LightLens`, `LightBehindCard`, `LightOnEdge`, `LensOpening`, `LensWipe`, `LightLift`), `GenerateLight.metal`, `WordCards.layer`, `WordDetailView.arrive`, `inSight`, `passLight`

## Context

On the cards of [0043](0043-word-page-cards-and-tabs.md) the old glow ([0018](0018-word-page-edit-mode.md)) swept up behind the card, and the answer started to come in 0.8 s later, one word or tile at a time. The user asked for a more detailed Generate animation and went from a Pinterest reference to our own glow, through sixteen versions in `docs/explorations/generate-light.html`, to "On the edge, quieter". The reviewed fixes are built in here and are not in that page.

## Decisions

### Look

- **One light, one path.** It waits behind the bottom of the card, climbs behind it and goes out behind its top edge. While it climbs, the card catches a thin light on its edge, which runs up both sides and meets in the middle of the top. When the two meet, the text opens from that point.
- **The edge light is weak (0.34 at its strongest), long and soft at both ends, with no bright point.** A stronger one was turned down: "I think the rim light should be more subtle and not very distracting". The eye should follow the text.
- **There is no edge light while it waits.** With one, the card's lower edge seemed to dissolve.
- **The waiting light is under half as strong as the old glow (0.46) and a deeper lilac.** The colours of `Theme.aiGlow` are mixed 30 % toward their own range from `low`, because the pale end turns grey at low strength.
- **The card keeps its grey.** A tint on the card, a ring and a glow that spreads from the card were all shown and turned down.
- **The card's shadow goes while the light is on** (`LitShadow`), or it would darken the light right next to the card.
- **The edge of the card is drawn as a superellipse** (exponent 2.6, radius × 1.2357). It follows SwiftUI's continuous corner to 0.09 pt; a circle is up to 0.39 pt off, which shows on a line of 2 pt.

### Timing

- **A quick answer is held for 1.9 s, then the light sets off;** the text can be read at about 2.7 s. The old way took 2.4 s plus 0.8 s. A slow answer sets it off at once and the climb takes 0.6 s in place of 0.98 s, so the text is there in half a second.
- **The answer goes into the page 0.12 s before the lens opens, without animation and still invisible.** The layout work then falls before the motion, and nothing moves while the text opens.
- **The old label stays in the view until the end** (`GenerateLight.open`) and the light fades it. A removal transition cannot do this: SwiftUI uses the transition from before the change, and that one fades at once.
- **Text at the foot of the card opens where it is.** The lens starts at the top, so examples and opposites came 0.2 s after their label had gone and looked squashed. For them it starts at 68 % of the card's height with 30 % of the bend, and their label goes 0.14 s later (`LightPiece.isLow`).
- **The full light plays once per visit to a word page.** After that the waiting light goes out and the text opens in 0.6 s, without edge light and lift.

### Interruptions

- **The page never waits for the light.** A touch that moves a card, a tab, the close key, edit mode and the entry card all call `leave`: the light goes out in 0.2 s, and the text ends plain from where it is. An answer that is not in the page yet goes in at once.
- **An answer for a card that is not in sight just appears** (`inSight`), and the light goes out. This includes another card, another definition, an open entry card and a page on top.
- **All light is a function of time, not a chain of animations.** `LightShow.look(at:)` gives every value for a moment, and leaving multiplies them. So nothing starts from zero and nothing can finish out of order.
- **A new question never changes a light that is running.** It gets its own waiting light, which comes up from zero while the other one ends. A second question while the first still waits shares its light.
- **The light goes with the page when it is pulled down** and comes back when the pull is cancelled (`LightGivesWay`).
- **In the background the answer goes into the page at once.** The display link stops there, so an answer held for the light could be lost.
- **Edit mode keeps the old glow and the old way in.** `passLight` hands a running question over in both directions.
- **Reduce Motion has no lens, no climb, no edge light and no sway.** The waiting light fades in and out and the text crossfades.

### Structure

- **Only small modifiers read the light.** `WordDetailView` reads just `open`, which changes twice per answer, so a frame does not draw the page again.
- **The lens is on the text, not on the card or a scroll view.** `layerEffect` cannot draw platform views.
- **`horizonGlow` is not changed.** The quiz uses it, so the card has its own shader with the same falloff and grain.

## Consequences

- On the cards `writeIn`, `keepOneByOne`, `expecting` and `holding` are no longer used. Edit mode and the older page styles still use them.
- `-demo detail -demoLight full|swipe|edit|close|again [-demoAt <seconds>]` with `-fakeAI` looks up an origin and interrupts it at that moment. Use it with `-uiTestStore -seedMany 12 -noBackfill`: the made-up answer is saved in the word.
