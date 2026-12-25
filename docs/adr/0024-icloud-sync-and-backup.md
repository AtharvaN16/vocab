# 0024. Backup file, SchemaV1 and the road to iCloud sync

- Status: Accepted for Stage A (backup file and SchemaV1). Stage B (iCloud sync) planned.
- Date: 2026-12-11
- Code: `app/Vocab/Backup.swift`, `app/Vocab/BackupDocument.swift`, `app/Vocab/WordStore.swift`, `app/Vocab/VocabStore.swift`, `app/Vocab/Models.swift`, `app/Vocab/MenuView.swift`
- Spec: [iCloud sync and backup design](../superpowers/specs/2026-12-10-icloud-sync-and-backup-design.md), issues [#26](https://github.com/AtharvaN16/vocab/issues/26) and [#27](https://github.com/AtharvaN16/vocab/issues/27)

## Context

Words lived in one unversioned SwiftData store on one phone, with no way to move them or get them back after deleting the app. Sync is planned through SwiftData's built-in CloudKit support, which needs a paid developer team. The launch team is undecided (a friend's paid account or a paid account of our own), and an iCloud container or App Group, once made, can't be moved to another team. So the work is in two stages: Stage A makes the store and a backup file ready on the current free team, with no new entitlements. Stage B turns sync on once the team is chosen.

## Decisions

### Backup file

- **One JSON file, `Rune-YYYY-MM-DD.json`, saved through the system file sheet.** Settings → "Your words" → "Back up words" writes it; "Restore from backup" reads one. Files or iCloud Drive keep it, so it needs no entitlement. (`BackupRows`, `BackupDocument`)
- **The file says what it is.** `"format": "vocab-backup"` and `"version": 1`; a file of another format, or a higher version, is refused with a message and nothing is written. A file with the right header whose body won't read is called damaged, not "not a backup", since people may edit these files by hand. (`BackupCodec.decode(_:)`, `BackupError`)
- **Everything in the file is readable.** Senses, details, curated lists, origin and quiz are written as JSON objects, not base64 blobs, so a file can be checked or repaired by hand. (`WordBackup`)
- **Dates are ISO 8601 in UTC, rounded to whole milliseconds.** Rounding (not truncating) lets a restored backup export to the same file. `Date.distantPast` (Favorites, never-studied `due`) survives the trip. (`BackupCodec.stamp(_:)`)
- **Restore merges and never wipes.** A word already in the store is merged into it by the rules below; a new word is added; collections match by `uid` first, then by exact name, Favorites by `isFavorites` (ADR 0036); links are wired in a second pass and links to unknown words are skipped. An existing collection keeps its own order and sort. If the save fails, the changes are rolled back and the error shown. (`BackupImporter.apply(_:to:)`)
- **Restore looks words up once.** It fetches every word once into a table by lowercased text and uses it for words, links and collections; `Word.find` fetches all words per call, which made a 2,000-word restore quadratic. `largeRestoreIsQuick` guards it.
- **"Updated" counts only words that changed.** A word counts if its data, study state, date, links or collections changed, so restoring the same file twice says "Nothing new in this backup". (`WordMerge.take(_:into:)` returns whether it changed anything)
- **The All words order is restored only into an empty store**, so restoring an old file can't reshuffle a list the user has arranged since. (`ImportResult.allWords`)
- **The result shows as a toast**: "Backed up N words", "Restored X new, Y updated", "Nothing new in this backup", or the error ("Couldn't open that file." when the picker fails). Whether the toast shows above the Settings sheet is still to be confirmed on the phone. If it doesn't, the fallback is a section footer that shows for 3 s. (`MenuView.notify`)
- **`SenseTag.words` is a set**, so two exports of the same store can list those words in a different order. The content is equal; the bytes are not.

### Merge rules

These are used by restore now and by the sync merger in Stage B. (`WordMerge`)

- **Words match by text, ignoring case.** `Word.find` returns the oldest match; `Word.findOrInsert` is the one way new words are added (search sheet, word page, seeds), so the store keeps one word per text even without a unique constraint.
- **The survivor is the oldest word** (earliest `createdAt`, then the smaller persistent ID). On restore the stored word survives but takes the file's `createdAt` when that is earlier, so a word re-added after a reinstall goes back to its original place in the deck.
- **Study state moves as one unit.** The six FSRS fields come all together from the copy with the latest `lastReview`; a copy never studied (nil) loses to any date. Mixing fields from two copies would make a schedule neither device produced.
- **Saved data keeps the survivor's value, else the first one present.** Curated list, mnemonic, details, origin and quiz.
- **Collections and links are unioned.** No self-links, and no second link between the same two words. A link keeps its direction when it moves to the survivor (ADR 0008: it is stored on the word whose page added it).
- **Duplicates on screen are skipped** and merged later, so a word can't vanish from under the reader. (`mergeDuplicateWords(in:skipping:)`)
- **Favorites merge into one.** The oldest (then smallest `uid`) survives and gets all the words; same-name user collections are never merged automatically, since two people's "Reading" lists may be meant to differ. (`mergeFavorites(in:)`)
- **A deleted duplicate is detached before `delete`.** SwiftData keeps a deleted object in inverse arrays until save, which made links point at the dead copy.

### SchemaV1

- **The models follow CloudKit's rules now, before any sync.** No unique constraint; every attribute has a default; every relationship is optional with an inverse. Freezing a model that CloudKit can't take would have meant a second migration at the worst time. (`SchemaV1`)
- **Stored relationships are renamed, and wrappers keep today's names.** `storedCollections`, `storedLinksOut`, `storedLinksIn` and `storedWords` carry `originalName`, so the existing store upgrades in place. `collections`, `linksOut`, `linksIn` and `words` read `stored ?? []`, so call sites didn't change.
- **Today's unversioned store opens with a one-schema plan.** `VocabMigrationPlan` has `SchemaV1` and no stages; SwiftData upgrades the old file by lightweight migration. Tested by `upgradesTodaysStore` and, once, on a copy of the phone's real store before the phone was upgraded: the upgraded copy matched the user's backup word for word.
- **SchemaV2 (2026-12-23) added `WordCollection.uid`**, with V1 frozen as nested copies and a lightweight stage (ADR 0036). The steps below now apply from V2.
- **Every future model change adds a schema version and a stage, and freezes V1 first.** `SchemaV1.models` points at the live `Word` and `WordCollection` classes. Before changing them, copy today's classes into `SchemaV1` as nested types (`SchemaV1.Word`; entity names stay "Word"), point `SchemaV1.models` at the copies, then change the live classes and list them in `SchemaV2` with a stage from V1. If V1 and V2 both point at the live classes, SwiftData can't match the store to a version, the open fails, and the app stops on every launch.
- **One place opens the store.** `VocabStore.container` for the app, `VocabStore.inMemory()` for BreakUI and tests; every configuration passes `cloudKitDatabase: .none` until Stage B. If the real store fails to open, the app stops (`fatalError`), so a failed upgrade never opens an empty store over the user's file.
- **Debug seeds use their own store.** `-seedDemo`, `-seedStress` and `-forgetDetails` open `debug.store` in Application Support, so test runs can't touch real words. `-uiTestStore` stays in memory. `-restoreWords` is gone: restore from a backup file instead.

### Stage B, still to do

- **Choose the launch team**, then create the iCloud container and App Group on it, and turn on CloudKit (`cloudKitDatabase: .automatic`) with the store in the App Group.
- **Moving to another team means a new app install.** Words move by "Back up words" → delete the app → install from the new team → "Restore from backup".
- **Run the merger after remote changes**, skipping words on screen.
- **Favorites tie-break: done (2026-12-23).** The oldest `createdAt`, then the smallest `uid`, wins on every device (ADR 0036).
- **The All words order moves to iCloud key-value storage**, since it isn't in SwiftData.
- **The word page re-reads the word before saving an edit**, so a change synced in meanwhile isn't overwritten.
- **Signing out of iCloud is accepted as Apple's behaviour.** The words stay on the device, and nothing extra is built for it.
- **Deploy the CloudKit schema to Production** before release; development schemas don't reach App Store builds.

## Consequences

The store is versioned and CloudKit-ready, and a user can always get their words out as a file. Change any of these only on purpose; when one changes, update this record in the same commit.
