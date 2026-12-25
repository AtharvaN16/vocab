# 0008. Data model and backfill

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/CollectionEditor.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/FSRS.swift`, `app/Vocab/Models.swift`, `app/Vocab/WordStore.swift`, `app/Vocab/Theme.swift`, `app/Vocab/WordDetails.swift`

## Context

Words, collections and FSRS scheduling live in SwiftData. Dictionary data is fetched, cached and may be curated by the user; the schema has to tolerate entries saved by older builds without a migration, and missing data is backfilled at launch. Since 2026-12-11 the models are versioned (`SchemaV1`) and follow CloudKit's rules; see [ADR 0024](0024-icloud-sync-and-backup.md) for the schema, the backup file and the merge rules.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Data model

- **Scheduling is minimal FSRS-4.5 with default weights, targeting 90% retention.** At 90% retention the next interval equals stability in days, which is why `review` sets `due` to `stability` days ahead (minimum 1) and Again to 5 minutes. (`FSRS`)
- **A user-edited word keeps its own curated list.** `Curated` is made from what the page showed the first time the word was edited and from then on is the only source for that word; Wiktionary's `senses` stay stored underneath, untouched. (`Curated`, `CuratedSense`, `Word.curatedData`)
- **User- and AI-written definitions have an empty part of speech.** Code that formats senses must handle the empty value. (`CuratedSense.partOfSpeech`, `Word.facts`)
- **An example's letter follows its definition's position; `senseID == nil` is a standalone example with no letter.** (`CuratedExample.senseID`)
- **Curated examples keep their own order**, the order the Usage page shows them, which may differ from the definitions' order. (`Curated.examples`)
- **Word links are two-way.** A link is stored once in `linksOut` of the word whose page added it (inverse `linksIn`); always read `linked` to get both directions. (`Word.linksOut`, `Word.linked`)
- **One word per text, kept by code, not by the store.** `Word.text` has no unique constraint (CloudKit doesn't allow one), so lookups go through `Word.find` (case-insensitive, oldest wins) and new words through `Word.findOrInsert`; restore merges a word into its existing copy. `WordMerge.mergeDuplicateWords` exists for Stage B sync ([ADR 0024](0024-icloud-sync-and-backup.md)) and isn't run yet, so case-only duplicates the old exact-case unique rule allowed ("Tacit" and "tacit") stay until then. (`Word.find`, `Word.findOrInsert`)
- **Relationships are stored optional and read through wrappers.** `collections`, `linksOut`, `linksIn` and `WordCollection.words` are computed over `storedCollections`, `storedLinksOut`, `storedLinksIn` and `storedWords`, which CloudKit needs to be optional; use the wrappers, and the stored names only in `#Predicate` or sort descriptors. (`Word.collections`, `WordCollection.words`)
- **FSRS state lives on `Word`: one schedule per word, shared across collections.** (`Word.stability`, `Word.due`)
- **Senses are re-cleaned on every read.** Entries saved before a fix to `Wiktionary.clean` still display correctly without a data migration. (`Word.senses`)
- **`Word.facts` grounds the explainer.** It hands the AI the shown definitions (first 8, with one example each) and then Wiktionary's usage notes when the word has any; the page doesn't show usage notes but Ask uses them. (`Word.facts`)
- **Usage notes passed to the AI are capped at 700 characters**, so a long note can't crowd out the question. (`Word.facts`)
- **Favorites is built in: always present, pinned at the top, never deletable, and only one.** `ensureDefaults(in:)` recreates and re-pins it; restore matches the file's Favorites to the existing one; `WordMerge.mergeFavorites(in:)` will fold a second Favorites arriving by sync into the oldest (Stage B, not run yet). (`WordCollection.isFavorites`, `WordCollection.ensureDefaults(in:)`, `WordMerge.mergeFavorites(in:)`)
- **Collections sort by `order`, then `createdAt`.** The tie-break keeps collections created before ordering existed (all `order == 0`) in a stable order. (`WordCollection.userOrder`)
- **"All words" sort and custom order live in UserDefaults, not SwiftData.** All words is not a `WordCollection`, so `AllWordsOrder` stores them in app settings; it is `@Observable` so the deck follows a change made in the edit sheet. Each other language has its own pair since 2026-12-24 (ADR 0039). (`AllWordsOrder`)
- **`WordDetails.senseTags == nil` means saved before the field existed; refetch.** Tags label each definition line in page order so current senses can be told from obsolete ones. (`WordDetails.senseTags`)
- **User-added similar and opposite words always show; the dictionary's are capped.** They are stored lowercased in `userAdded` (typed, or AI suggestions the user kept); nil means none. (`WordDetails.userAdded`)
- **Words are capitalised for display only.** `capitalizedFirst` uppercases the first letter on cards and the word page; the word is stored and spoken exactly as saved ("lambent"), so lookups and speech aren't affected. (`String.capitalizedFirst`)
- **User collection order starts at 1.** Favorites sits at order 0 or below, so it stays first everywhere collections are sorted by `WordCollection.userOrder`. (`CollectionEditor.saveEditOrder()`)
- **`pronunciationsChecked` is an optional flag that marks per-accent IPA as fetched.** It is `Bool?` so `WordDetails` saved before per-accent IPA still decode (as nil), and it is set true once `ipaUS`/`ipaUK` have been read from a fetch, even when both came back empty. The launch backfill re-fetches only words where it is not true; using a nil `ipaUS` as the test would re-fetch words that simply have no accent IPA on every launch. (`WordDetails.pronunciationsChecked`, `DeckView.backfillPronunciations()`)
- **`Sense.formOf` is optional and older senses fall back to the wording.** Senses saved before the field existed decode with nil, so `SenseRanker` still recognises pointer definitions by the `formOfWording` regex; don't make the field required or drop the regex while such words may be stored. (`Sense.formOf`, `SenseRanker.isNoise(_:)`)

### Details backfill

- **The details backfill skips words on screen, and re-checks after the fetch.** Words saved before details were fetched at save time get them once, in the background (after a 2 s delay, 300 ms between words). The details' sense labels decide which definitions a card and its page lead with, so a visible word (top card, neighbours, open page, Ask panel word) is skipped, before and again after the fetch, or its definition would change under the reader. (`DeckView.backfillDetails`, `DeckView.onScreen`)
- **The pronunciation backfill merges only the IPA.** Words saved before per-accent IPA existed get `ipaUS`/`ipaUK` merged into their existing details, so nothing else on the page shifts; `pronunciationsChecked` is only set on success, so a failed fetch retries next launch. (`DeckView.backfillPronunciations`)
- **Words with an open page are skipped by the pronunciation backfill.** The page holds its own copy of the details and its next edit would write the IPA back out; the check runs before and after the fetch. (`DeckView.backfillPronunciations`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
