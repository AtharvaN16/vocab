# Hold-to-add button on related-word pills

Date: 2026-12-01. A small change, agreed in conversation.

## Intent
On the word detail page, synonym and antonym pills show at a glance which words are already in Vocab, and let you add the rest with a deliberate hold, with clear feedback.

## Design (as agreed)
- **In Vocab:** a filled pill. A tap opens the word (zoom from the pill).
- **In the list but not in Vocab:** an outlined pill with a filled round button on the **left** of the word, holding a plus.
- **Hold** (anywhere on the pill, 1 s, with the existing build-up haptics): the plus's two strokes shrink to the centre while a ring draws around the button and fills.
  - Letting go early drains the ring in about 0.2 s and the plus grows back.
- **Ring full:** the strokes grow out of the centre as a tick. A success haptic plays and the "Word added" toast shows. About 0.6 s later the button folds away and the pill fills like a saved one.
- **If saving fails:** an error toast, and the pill returns to the outlined pill with its plus.
- **Edit mode:** × only takes a word off this word's list. Removing a word from the app happens only by long-pressing its card in the deck.

## Approaches considered
1. **Morphing strokes (picked).** After benji.org's morphing icons, both glyphs are the same two lines, and the lines that aren't needed shrink to the centre point. It is one shape with animatable endpoints.
2. **Crossfading SF Symbols** (plus → progress → checkmark). Simpler, but it reads as a swap rather than one object changing. Kept only for Reduce Motion.

## Calls made by Claude
- (Changed at the user's request.) The button is a grey raised key (`RaisedFace`) with an ink plus. While held, the key fades into a raised grey ring (lit top, thin edges, drop shadow) that a 4 pt bright orange arc (`systemOrange`) fills. Done: a raised pale mint key springs up under a larger (13 pt), heavier deep green tick (picked from the styles picker, option Added d; bright green with a white tick was too low in contrast).
- The whole pill takes the hold, because the button alone (28 pt) is a small target on a scrolling page.
- Reduce Motion: the plus and tick crossfade; the ring still fills, because it shows progress.
- The look-up, save and two-way link code removed earlier is restored as it was.

## Final picks (styles picker, 2026-12-01)
Waiting a (grey raised key), Holding a (raised grey ring, orange fill), Added d (mint key, deep green tick), In Vocab pill a (flat grey), Not-added pill a (outline). This matches the build on the phone.
