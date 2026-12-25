# 0044. Lasting IDs: the daily word list, collection IDs and forgotten places

- Status: Accepted
- Date: 2026-12-23
- Code: `app/Vocab/DailyWords.swift` (`DailyWordList`, `DailyWordEntry`, `DailyWordState`, `DailyWordPicker`, `DailyWords`), `app/Vocab/DailyWords.json`, `scripts/daily_words_check.py`, `app/Tools/checks/DailyWordsCheck.swift`, `WordCollection.uid`, `WordCollection.older`, `SchemaV2`, `Word.delete(_:in:)`, `CollectionBackup.uid`

## Context

The user asked whether to give people a new word every day, and how to do it for free with quality control (2026-12-18). The plan is a list of hand-approved words shipped inside the app; the phone picks today's word itself, with no server and no database. For that list to last for years, three rules matter: track things by what they are, not by where they sit; give the file a version; and never delete, only mark as removed. The user then asked for the same rules across the app's own data, favorites and collections included (2026-12-23). That review found two gaps: collections had no lasting ID, and deleted words kept their place in custom orders.

## Decisions

### Daily word list

- **The list is one JSON file in the app, `DailyWords.json`: `{"version": N, "words": [{"word", "since", "removed"?}]}`.** No server and no database. It ships empty (version 1) until the word review is done. (`DailyWordList`)
- **The list only grows.** New words go at the end with `since` set to the new version. A bad word gets `"removed": true` and stays in the file. Entries are never deleted, renamed or moved. `scripts/daily_words_check.py` enforces this: the pre-commit hook compares with `HEAD`, and CI compares with `origin/main` (checkout uses `fetch-depth: 0`). Any change must raise `version`.
- **The phone remembers words, not positions.** `DailyWordState` keeps `shown` (day → word), `skipped` (lowercased words) and `seenVersion`, as JSON in UserDefaults under `dailyWords.state`. Inserting or removing entries can't shift anyone's history. (`DailyWords.state`)
- **Today's word is the first live entry not shown on another day, not skipped and not already saved** (ignoring case). It stays the same all day. A word removed from the list is replaced the same day. Skipping today's word hides it until tomorrow, and no second word is offered. When the list runs out, nothing is shown and nothing is recorded. (`DailyWordPicker.word(on:list:saved:state:)`)
- **Days are the phone's local calendar date, as `yyyy-MM-dd`.** (`DailyWordPicker.dayKey(_:calendar:)`)
- **`since` lets the app tell what's new** after an update (`DailyWordList.newWords(since:)` against `seenVersion`).

### Collection IDs

- **Every collection has a lasting `uid`** (a UUID string, set in `init`). Collections were matched only by name, so restoring an old backup after a rename made a duplicate, and `persistentModelID` differs on every device.
- **The ID came in through `SchemaV2`, with V1 frozen as nested copies** (`SchemaV1.Word`, `SchemaV1.WordCollection`) and a lightweight V1 → V2 stage, as ADR 0024 requires. The stored default is `""`. A schema default is a single value, so collections already in the store couldn't each get their own UUID that way; `WordCollection.ensureDefaults(in:)` gives every collection with an empty `uid` a new one at launch. (`upgradesV1StoreAndGivesCollectionsIDs`)
- **Backups carry the ID, and restore matches by ID first, then by name.** `CollectionBackup.uid` is optional, so files from before the change still read and match by name as before, and an older app reading a new file ignores the key. A restored collection keeps the file's ID. The backup format stays at version 1. (`BackupImporter.apply(_:to:)`)
- **Favorites picks the same survivor on every device:** oldest `createdAt`, then smallest `uid`, then the persistent ID as a last resort. Every Favorites is created at `.distantPast`, so without the ID two phones could each keep a different one. (`WordCollection.older`, `WordMerge.mergeFavorites(in:)`)

### Forgotten places

- **Deleting a word removes it from every custom order** (each collection's `wordOrder` and every language's `AllWordsOrder`). Before, a word deleted and later added again went back to its old slot instead of to the top as new. The match is by token (ADR 0036), so deleting the French "coin" leaves the English one in place. A token still held by another word keeps its place. (`Word.delete(_:in:)`, used by `DeckView.commitDeletes` and the word list's Remove)
- **Words keep matching by text and language.** Word text can't be edited, and the token is already the merge key (ADR 0024, 0036), so words don't need an ID of their own.
- **User data is still really deleted, not marked removed.** The "removed" rule is for lists we ship, which people's history points at. A user's own deletes should be real, and CloudKit carries deletes itself.

## Consequences

The daily word file can grow for years without breaking anyone's history, and the rules are checked before every commit and in CI. Collections now survive renames across backups, and Stage B no longer needs a separate Favorites tie-break. The next model change starts from `SchemaV2`: freeze it the same way (nested copies, then `SchemaV3` and a stage).
