# 0030. Nothing moves under the finger; closing never eats taps

- Status: Accepted
- Date: 2026-12-14
- Code: `WordSheet.buttons`, `addReady`; `Toast.swift` (`Toaster.takesTouches`); `DeckView.studyDoneCard` (`doneArmed`); `BottomSheet.sheetLayer`, `present`; `FormingCard`, `QuizLoading` scrims; `AskStage` ink task; `IslandSearch` park (`entryRun`); `ReorderList` (`settles`); `MenuView.section(alert:)`; `AskView` dictation error; `SearchView` suggestion order; `WordDetailView` header, `SmallAction(reserve:)`
- Exploration: `docs/explorations/jumps-and-interruptions.html`

## Context

A layout-shift and interruption audit (2026-12-14) found buttons that move or change meaning just as they can be tapped, content pushed by late data, and closing layers that keep catching taps. The user asked for the fixes and left the four design calls to Claude.

## Decisions

- **The Searching card has both button slots from the start.** Add sits in its disabled grey look until the payoff, then fills; Cancel never stretches across Add's spot. When the leading button turns from Cancel into Ask AI, it ignores taps until the card settles (0.6 s), so a tap meant for Cancel can't open Ask.
- **Something that just arrived under the finger ignores taps until it has arrived.** Toasts pass taps through for their 0.35 s entrance, so a tap aimed at a toolbar button reaches it; the study-done button arms after 0.5 s, so a habit tap on a quiz tile can't start a new session. A toast also stops catching taps the moment it starts leaving, because it sits over the card in the centre (0012).
- **Hold-to-add keeps its fold.** The + folding away 0.6 s after the hold is the confirmation of the user's own action and animates, so the neighbours sliding is expected movement, not a shift.
- **Generated examples keep their write-in with no placeholder.** The insert answers the user's Generate tap and already animates; a skeleton would add a new element to a designed AI moment.
- **Reserve, don't insert.** The word page always reserves the pronunciation line; Generate keeps the width of "Generating…"; the API key error replaces its footer in the same slot; Ask's dictation error sits over the button row (the hide-keyboard arrow steps aside); search keeps visible suggestions in place and adds new ones below.
- **Closing layers stop catching taps the moment they start closing** (bottom sheets, the forming-card fog, quiz loading), a sheet reopened mid-close turns around from where it is, and every delayed state change checks it still belongs to the current run (Ask ink, Ask park, reorder settle, delete).
- **The pinch stays off while a card is flying** (0028).
