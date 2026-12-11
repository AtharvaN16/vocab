# 0021. Pronunciation and respelling

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/PronunciationLine.swift`, `app/Vocab/Respelling.swift`, `app/Vocab/Theme.swift`, `app/Vocab/WordDetailView.swift`

## Context

Pronunciations come from Wiktionary IPA lines labelled by accent, and are shown as a readable respelling alongside system speech.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **The respelling stays 5s after the voice.** Once the word has played its respelling shows under it and leaves 5s after the voice ends (it stays while VoiceOver is running). (`WordDetailView.sayShown`, `WordDetailView.respellHold`)
- **Speaking spotlights the word through the fog (2026-12-11).** While the word is spoken the top bar, the section cards and the bottom bar take the app's fog (`backdropFaded`: 70% toward the page colour and the 8pt blur, ADR 0003); the word, its speaker and its respelling stay sharp. It comes in on a 0.25s strong ease-out, holds 1.2s after the voice ends so the word holds the stage, then clears over 0.6s ease-in-out. The user picked "Hazy + Deep" in docs/explorations/dims-fades-blurs.html, which replaced a plain 0.18-opacity dim (`spotDim`) so the page has one backdrop language. (`WordDetailView.spotlit`, `WordDetailView.spotHold`)
- **Each play has a run number.** `sayRun` guards every callback and delayed task so a play interrupted by a new tap can't end the new play's dimming, waves or respelling. (`WordDetailView.sayRun`, `WordDetailView.pronounce`)
- **Play choreography.** As the voice starts, the page dims (0.25s), the respelling writes in under the word (unless still there), and the speaker's waves and the respelling's shimmer run until the voice ends. The page stays dimmed 1.2s more then returns (0.6s); 5s after the voice the respelling leaves, except with VoiceOver on. A tap meanwhile restarts it all and cancels both timers. (`WordDetailView.pronounce`)
- **Only the latest utterance reports.** `SpeakerDelegate.current` holds the utterance in flight and callbacks for any other are dropped, so a cancelled utterance can't fire the new one's start or finish. (`SpeakerDelegate.current`)
- **Speech callbacks run in place on the main thread and hop to it otherwise.** AVFoundation doesn't say which thread delegate callbacks arrive on. On the main thread they run immediately via `MainActor.assumeIsolated`, because a cancel inside `stopSpeaking` must report before `say` installs the new callbacks; elsewhere they hop to the main actor rather than trap on the isolation check. (`SpeakerDelegate.deliver`)
- **A finish is reported once.** `fire` clears `current` when it reports a finish, so the fallback in `Speaker.say` can't finish the same utterance a second time. (`SpeakerDelegate.fire`)
- **Use the best installed voice, never a novelty voice.** Premium over enhanced for the chosen accent's language; with neither installed, fall back to `AVSpeechSynthesisVoice(language:)`, the system's own pick, rather than whichever default-quality voice happens to be listed first. (`Speaker.voice(for:)`)
- **Stop before taking new callbacks.** `say` calls `stopSpeaking(at: .immediate)` first, which fires the old utterance's finish to the old caller; only then are the new callbacks installed. (`Speaker.say`)
- **A cancel not yet reported is reported by `say`.** The cancel callback may arrive later and off the main thread; if `current` is still set after stopping, `say` clears it and calls the old `onFinish` itself, so the old caller's finish still runs exactly once before its callbacks are replaced. (`Speaker.say`)
- **In American respelling an r followed straight by a vowel is the next syllable's onset, not r-colouring.** So "very" respells VE-ree and "spirit" SPI-rit, while "near" stays neer; without the vowel lookahead the r would be swallowed as r-colouring of the vowel before it. Covered by `RespellingCheck` (spirit, very, near). (`Pronunciation.tokenise(_:accent:)`)
- **American and British IPA are read from the raw lines of a Wiktionary Pronunciation section so accent labels survive.** A line's label comes, best source first, from an inline `<a:…>` modifier on the IPA itself (`/ˈwɔː.tə/<a:RP>`), then the IPA template's own `a=`, then `{{a|…}}`/`{{accent|…}}` on the same line, then another template's `a=` on that line (`{{enPR|târ|a=GA}}`), else it is inherited from a labelled line above it at a shallower `*` depth (`* {{a|en|GA}}` then `** {{IPA|…|a=cot-caught}}`). An unlabelled line fills both accents only as a fallback. Covered by `RespellingCheck` (water, read, obdurate, red, inline). (`Pronunciation.ipas(inSection:)`, `Pronunciation.labelTokens(in:ipa:)`)
- **Accent labels are matched as whole comma-separated tokens, never substrings.** "GA,CA" counts as American; "Australia" and "Scouse" are not American or British and must not be read as either. Covered by `RespellingCheck` (australia). (`Pronunciation.classify(_:)`)
- **Feature labels such as "cot-caught", "non-near-square" or "Mary-marry-merry" are variants within the accent above, not places.** They classify as `.variant` and inherit the enclosing accent's label; treating them as another place (`.other`) would drop the American IPA for words like water, whose GA lines carry only cot-caught labels. (`Pronunciation.classify(_:)`)
- **The respelling writes in under the word as it is spoken.** It shows while the word plays and for a few seconds after. Syllables are joined by hyphens at 20 pt medium in `.ink3`; the stressed syllable is in capitals, semibold, in `.ink2`. Each syllable, with the hyphen before it so the two arrive as one piece, comes into focus from a 5 pt blur and 6 pt below on a soft spring (0.45 s), 70 ms apart in spoken order, so the line arrives about as fast as the voice says the word. It leaves the same way, left to right, back down into the blur. While the voice speaks, a soft band of full ink sweeps across it (0.9 s per pass). With Reduce Motion it fades in and out whole, with no sweep. (`PronunciationLine`, `WriteIn`)
- **Each syllable carries the hyphen before it.** The hyphen and syllable write in as one piece; joining syllables with a separator would leave hyphens standing before their syllables arrive. (`PronunciationLine.syllable(_:_:lit:)`)
- **The shimmer is a soft band half the line wide (at least 60 pt) that never reaches full opacity.** Its edges are smoothstep-eased and it peaks at 85%, following the app's rule for fades (eased, peak below 1; linear masks read harsh). It travels from wholly off the left to wholly off the right with a smoothstep ease, so it gathers pace across the line and slows as it leaves, and repeats while the voice plays. (`PronunciationLine.shimmerBand`, `PronunciationLine.bandStops`)
- **The respelling's exit eases in and out (0.35 s, 50 ms stagger) rather than springing.** Its leaving is unhurried and unasked-for, so it eases both ways; arrivals spring. (`WriteIn.animation`)
- **A word with no respelling plays without dimming the page.** The spotlight exists to light the respelling line as the word is spoken; with no respelling there is no line to light, so only the voice plays. (`WordDetailView.pronounce()`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
