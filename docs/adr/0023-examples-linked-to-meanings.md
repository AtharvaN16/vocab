# 0023. Examples linked to meanings

- Status: Accepted
- Date: 2026-12-11
- Code: `app/Vocab/ExampleLinking.swift`, `app/Vocab/Curated.swift`, `app/Vocab/MeaningSorter.swift`, `app/Vocab/Models.swift`, `app/Vocab/WordDetailView.swift`, `app/Vocab/DeckView.swift`
- Evidence: [2026-12-10 example ↔ meaning benchmark](../research/results/2026-12-10-example-meaning-links.md)

## Context

The Examples card in edit mode shows each example under the meaning it uses ([0018](0018-word-page-edit-mode.md)). Generate used to ask for two sentences in one reply, each starting with the letter of its meaning, and read the letter back. When the letter was missing, the example was saved with no meaning and showed under no heading, as if it belonged to the last one. The benchmark found the default Groq model always writes the letter on words with two or more meanings, so the likely sources are words with one meaning, other engines, and examples made before the word had meanings. Matching the letter after the fact can't be fixed with better parsing, because nothing in a free-text reply guarantees the letter is there or correct. The engines are Groq, five bring-your-own-key providers and Apple's on-device model, and they don't share one structured-output mode.

## Decisions

### Making examples

- **The link comes from the request, not the reply.** Generate decides which meanings get a sentence before asking, sends one request per meaning, and links each sentence to the meaning it was asked for. The reply only carries sentences, and a leading `(x)` letter is stripped if a model adds one anyway. Chosen over JSON or structured output, which each provider and Apple handle differently. (`ExampleSlots.pick(_:total:)`, `WordDetailView.generateExamples(with:only:fail:)`)
- **Which meanings get the two new sentences.** No meanings: one request for two unlinked sentences. One meaning: one request for two, both linked to it. Two or more: the two meanings with the fewest examples, ties to the earlier meaning, one sentence each, requested in parallel. (`ExampleSlots.pick(_:total:)`)
- **A meaning's + generates one sentence for that meaning.** In edit mode the + beside each meaning (and the "+ Add" under unlinked examples when the word has no meanings) sends a single request for one sentence linked to it, instead of opening a text field. It uses the same prompt, checks, glow and failure toast as Generate; the pressed + turns into the pulsing AI sparkle while it works, and every + is disabled until the sentence is in. A meaning with no examples shows a faint "No examples yet" in the example font, so its heading isn't mistaken for an example. (`WordDetailView.generateExample(for:)`)
- **Asking for a specific meaning trades a little accuracy for coverage.** In the benchmark a second model agreed with the requested meaning 96% of the time, against 100% when the model chose meanings itself, because the app now asks for the neglected and harder senses too.
- **The prompt names the meaning and the meanings to avoid.** Each request sends the meaning to show plus the word's other meanings under "Do not use these other meanings", so the model doesn't drift to the more common sense. (`ExamplePrompt.user(word:meaning:otherMeanings:existing:count:)`)
- **A sentence without the word is never saved.** The reply must contain the headword or an inflection of it, which also rejects refusals and preambles such as "Sure! Here are two sentences:". The forms cover regular endings, doubled consonants (*abetted*), *-ically*, *-le* → *-ly*, *-en* participles (*smitten*), curly apostrophes and multi-word headwords (*bêtes noires*). Vowel-change forms such as *clove* for *cleave* are still rejected, and that slot fails. For headwords of seven letters or more, a doubled consonant may be single or double, so a word saved as *flabergast* still matches *flabbergasted* (and the other way round); shorter words stay exact so *later* doesn't match *latter* or *diner* match *dinner*. The forms list is the one the reading view uses to highlight the word, so a saved sentence always has something to highlight. (`WordForms`, `WordForms.loose`, `ExamplePrompt.parse(_:word:existing:count:)`)
- **Links are checked again when the sentences arrive and again when they're written in.** A meaning deleted while Generate was running, or during the 0.8 s write-in, loses its sentence and the other one is kept; a meaning edited meanwhile keeps its link, since links are by id. Duplicates of existing examples, or of each other, are dropped. (`ExampleSlots.assemble(_:into:)`, `ExampleSlots.keeping(_:in:)`)
- **One failure toast for the whole press.** If every request fails or nothing usable comes back, the card shows "Couldn’t generate. Try again." as before; if one of two requests fails, the other's sentence is kept without a toast.

### One rule for stored examples

- **An example has no meaning only while the word has no meanings.** Every read and write of `Word.curated` passes through one normaliser: with one meaning, every example links to it; with two or more, an example with no meaning, or a meaning that no longer exists, joins the first meaning and is marked `guessed`. Chosen over fixing links at each call site, which is how the bug happened. (`Curated.normalized`, `Word.curated`)
- **`guessed` is optional in the stored JSON.** Words saved before this decode unchanged; the field is absent for certain links. (`CuratedExample.guessed`)

### Sorting guessed links

- **Guessed links are sorted by AI in the background, never on screen.** A sweep asks the AI which meaning each guessed example uses, one request per example, and moves it there. It runs when the app becomes active and when a word page closes, skips any word whose page is open, and makes at most 10 requests per sweep. Moving rows while someone reads or edits them was rejected. (`MeaningSorter.sweep(_:skipping:)`, `MeaningSorter.open`)
- **Failures are silent and retried.** The sweep shows no UI. Being offline, rate-limited or without a key ends the sweep and leaves the word pending for the next activation. Any other error, such as a refused request, or an answer that isn't a valid letter, leaves that example guessed and skips it until the next launch, so one bad example can't hold up the rest of the queue. (`SortRetry.endsSweep(_:)`) The Templates engine never sorts. (`MeaningSorter.sweep(_:skipping:)`)
- **Answers that no longer apply are ignored.** An answer is applied only if the example still exists, is still guessed, and the meaning still exists. (`Curated.applyingSort(_:)`)
- **Pending words survive relaunches.** The queue is a list of lowercased word texts in `UserDefaults` (`meaningSort.pending`). The first sweep after this change scans every word once (`meaningSort.scanned.v1`) to pick up examples saved without a meaning before it. (`MeaningSorter.enqueue(_:)`)
