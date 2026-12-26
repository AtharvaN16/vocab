# 0014. Debug tooling

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/AddToCollectionView.swift`, `app/Vocab/BreakUI.swift`, `app/Vocab/CardHeart.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/HitchMonitor.swift`, `app/Vocab/SlowNetwork.swift`, `app/Vocab/WordPills.swift`

## Context

Debug builds carry launch arguments for measuring motion and testing network, AI and deck paths on device. They are compiled out of release builds with `#if DEBUG`.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **`-tapPill N` taps the Nth pill of the first AI answer for recordings.** DEBUG only. It waits 1.5 s so the pill has settled, fires once per launch, and calls the same tap handler as a finger, so pill-to-card motion can be recorded without touching the screen. (`DebugPillTap`)
- **`-autoToggle` measures what one collection toggle costs.** DEBUG only. In the Save to sheet it waits 1.5 s, then toggles the first collection 8 times 700 ms apart, calling `HitchMonitor.shared.mark()` before each and printing the synchronous toggle time; run it with `-hitchLog` to get the worst frame after each toggle on device. (`AddToCollectionView.body`)
- **`-hitchLog` logs main-thread CPU per frame, not wall-clock frame intervals.** DEBUG only. Charging the main thread's CPU time since the previous display-link tick to the frame that just ended keeps the numbers about the app's own work even when the Mac running the simulator is busy. `mark()` (called when a card is thrown, and by `-autoToggle`) prints the costliest frame of the next 300 ms as `THROW worst/total`; every 2 s it prints the costliest frame overall as `WINDOW worst`. (`HitchMonitor`)
- **`-layerDump` prints a census of the key window's layers every 0.3 s.** DEBUG only. It counts layers with filters (blur, with radius and size), masks, clips and group opacity over sublayers, the things that cost offscreen render passes, so a change to effects can be checked from the console without running Instruments. (`LayerCensus`)
- **`-slowNet <seconds>` delays every request and bypasses the URL cache.** DEBUG only (default 3 s when no number follows). Each request is held for that long before going out on an ephemeral, cache-less session, so pages can be checked for content that jumps when data arrives late. (`SlowNetwork`)
- **`-restoreWords a,b,c` re-adds missing words.** It looks each word up again on Wiktionary and saves any that are not in the store, to recover a deck after test deletes. (`DeckView.debugHooks`, `DemoSeed.restore`)
- **`-forgetDetails` drops every word's fetched details.** Pages then load them from the network again, for testing loading states. (`DeckView.debugHooks`)
- **`-demo askdetail` opens the first word's page and taps its Ask AI.** After 2 s it calls `closePageIntoCard`, to record the page-into-card close. (`DeckView.debugHooks`)
- **`-demo detailclose` opens and ✕-closes the first word's page three times.** 2.5 s apart, for recording the ✕ close and hitch traces. (`DeckView.debugHooks`)
- **`-demo detail -demoWord <text>` picks which word's page opens.** Falls back to the first word. (`DeckView.debugHooks`)
- **`-demo turns [-demoFast]` swipes 16 cards, four each way.** It drags 84 pt in six steps and throws at 1300 pt/s, 1 s apart or 150 ms apart with `-demoFast`; `-hitchLog` then prints the frames of each swipe. Use it with `-seedDemo -noBackfill`. (`DeckView.debugHooks`)
- **`-demo dust` lifts the card and plays the delete three times, keeping the word.** It calls `delete(_:keep: true)`, so the burst can be recorded without losing data. (`DeckView.debugHooks`, `DeckView.delete`)
- **`-seedDemo` adds only missing words.** It can be run again on a deck that already has words; seeded words go into a Literary collection. (`DemoSeed.run`)
- **`-seedStress` creates a worst-case word for the detail page.** "incomprehensibilities" with three long definitions and examples, more synonyms and antonyms than fit, a long usage note and links to every other saved word; running it again resets it. (`StressSeed`)
- **`-lightLog` logs each card light pool once a second.** Every `CardLightPool` prints its size, tilt, following state and the sensor status (`MotionLight.status`: users, active, Low Power, sample rate, angles and level) under a short per-pool tag, to compare what each card is drawing. (`CardLightPool`, `MotionLight.debug`)
- **`-demo searchpick [-demoWord <text>]` films Search's forming card.** It opens Search and picks the word (default "sanguine") three times, 1.5 s apart and holding each card 4 s, so a recording catches the forming card repeatedly. (`DeckView.debugHooks`)
- **The searchpick demo puts the keyboard away before each pick.** A real tap on a suggestion dismisses the keyboard first, so the demo resigns first responder and waits 0.5 s; otherwise the filmed card forms over a keyboard a user would never see. (`DeckView.debugHooks`)
- **`-breakUI` (or `-data demo|worst|empty|one|huge`) swaps the store for a worst-case fixture.** DEBUG only. A small Demo / Worst / Empty / One / 1,284 switch sits in the home-indicator strip (long-press hides it). Demo is the real store; every other set is a fresh in-memory store seeded by `BreakUIFixture`, so real words are never touched. The choice persists in UserDefaults and `-data` overrides it. In the worst set, `-demoWord X` makes X the first card. Launch with `-noBackfill`, so the backfill doesn't refetch fixture details. (`BreakUI`, `BreakUIFixture`, `BreakUIWords`, `VocabApp.root`)
- **`-demoSection <id> [-demoEditMode]` opens the word page at a section.** Ids are meaning, usage, related and origin in reading mode; synonyms and antonyms in place of related with `-demoEditMode`. `-demoEditMode` then turns on edit mode. Used with `-demo detail -demoWord X` to capture each section without touching the screen. (`WordDetailView.demoEdit`)
- **`-demo shuffle` checks the shuffle key.** It shuffles up to 11 times and prints whether a word repeated and whether the deck order changed, then six quick presses, then opens the word list in the middle of a swap. Run it with `-uiTestStore -seedMany 12 -noBackfill`, so no real words are used. (`DeckView.debugHooks`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
