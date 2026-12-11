# iCloud sync and backup — design

- Date: 2026-12-10
- Issues: [#26](https://github.com/AtharvaN16/vocab/issues/26) (backup and restore), [#27](https://github.com/AtharvaN16/vocab/issues/27) (version the data model); prepares [#32](https://github.com/AtharvaN16/vocab/issues/32) (save from other apps)
- Checklist: `docs/pre-launch-checklist.md`, section 1

## Why

Everything a person builds in Vocab (their words, curated definitions, collections, links and study history) lives only in one on-device SwiftData store. Deleting the app or changing phones loses it, and that has already happened once in testing (`-restoreWords` exists because of it). Before launch, while the only data is the developer's own, is the cheapest moment to make the store sync-ready and to freeze its shape. After launch every model change becomes a migration on other people's data.

**Success:** a person's words appear on a second device signed into the same iCloud account, survive a delete-and-reinstall, and can be saved to and restored from a file. The developer's current words on their iPhone come through the change intact.

## Goals

1. **iCloud sync** of all word data through SwiftData's built-in CloudKit support, in each person's private iCloud database.
2. **Backup file**: export everything to one JSON file and import it back, from Settings.
3. **Shared store location**: the store lives in an App Group container so a future share extension (#32) can read and write it.
4. **Versioned schema**: the sync-ready models frozen as `SchemaV1` with a `SchemaMigrationPlan`, so later changes are planned migrations.
5. **Duplicates merged**: sync can produce two copies of the same word or two Favorites collections; the app merges them.

## Non-goals

- Syncing app settings (appearance, accent, AI engine and model, API keys). They stay per-device. API keys stay in the device Keychain and are never synced or exported.
- A sync status indicator, a sync on/off switch in the app (iOS Settings → iCloud already has a per-app switch), or conflict-resolution UI.
- Sharing words or collections between different people (CloudKit sharing).
- The share extension itself (#32). This work only moves the store so it can exist later.
- A Mac or iPad app.

## Anti-goals (would count as failure even if sync works)

- Losing or duplicating any of the developer's existing words, curated edits, links or study state during the move.
- A word's definition, card order or study schedule changing on screen because the **duplicate merger or a backfill** ran while the person was reading it. Real edits arriving from another device show up live, as sync should (Claude's call). The one guard they need: the word page holds its own copy of the details (ADR 0008), so before saving it re-reads the stored word and applies only its own change, never writing back a stale copy over a synced one.
- New visual chrome. The only visible change is two rows in Settings, in today's style.
- Making the app depend on iCloud: never signed in, or with iCloud off for Vocab, it must work exactly as today on local data.

**Signing out is accepted as Apple does it (developer's decision).** When someone signs out of iCloud, Apple's sync removes the synced words from that phone. They stay in iCloud and return on sign-in. No extra work; record it in the ADR, and confirm the behaviour during the two-device test.

## Constraints

- **Signing:** iCloud and App Groups need a paid Apple Developer Program team. The developer will use a friend's paid team, not their own free team (`V69PL7U8EX`), and may later move to their own paid team. Which one the app launches from is undecided (see §6, Stage B). The friend must add the developer to the team with access to certificates, identifiers and profiles. `DEVELOPMENT_TEAM` moves to that team in `app/Config/Local.xcconfig` (git-ignored). `com.atharvan16.vocab` may already be registered under the free team and unavailable, so the bundle ID may change (the xcconfig already supports `PRODUCT_BUNDLE_IDENTIFIER`).
- **Permanent identifiers:** the iCloud container (`iCloud.<bundle id>`) and App Group (`group.<bundle id>`) can never be deleted or renamed once created, and they belong to the friend's team. They are chosen once, after the bundle ID is final.
- **CloudKit model rules:** no `@Attribute(.unique)`; every attribute optional or with a default; every relationship optional and with an inverse; no `.deny` delete rule.
- **CloudKit production schema:** before release, the schema must be deployed from Development to Production in the CloudKit Console. After that, record types and fields can be added but never removed or renamed. Add this to the pre-launch checklist.
- **Project rules:** no comments in `app/` (ADR 0001); decisions go in `docs/adr/`. UI follows `DESIGN.md`. After app changes, install and launch on the physical iPhone. Ask before booting any simulator.

## Approaches considered

1. **SwiftData's built-in CloudKit sync plus a JSON export (chosen).** Apple syncs record by record into each person's private iCloud database, at no cost to the developer. It needs the model changes above and a duplicate-merge step. It's the only option that gives real sync, and those model changes are cheapest to make now, before launch.
2. **One JSON file in iCloud Drive.** No model changes, but the whole library is one file, so two devices editing close together lose one side's changes. Rejected: not real sync.
3. **Export only, relying on the phone's own iCloud Backup.** Least work. Device backups already include the store, so restoring a new phone keeps words. Rejected: no sync, and deleting the app still loses words.

The developer picked 1.

## Design

### 1. Sync-ready model (`SchemaV1`)

The current `Word` and `WordCollection` become CloudKit-legal and are frozen as `SchemaV1: VersionedSchema`. The container is built with a `SchemaMigrationPlan` that has V1 and no stages yet.

- `Word.text` loses `@Attribute(.unique)`. Every non-optional stored property gets a default (`text = ""`, `createdAt = .now`, `sensesData = Data()`, `WordCollection.name = ""`).
- Relationships become optional (`Word.collections`, `WordCollection.words`, `Word.linksOut`, `Word.linksIn`). Call sites keep reading non-optional arrays through computed wrappers, so the ~50 places that use them don't change shape. *(Builder's call how: keep the stored names with optional types and add wrappers, or rename the stored properties with `@Attribute(originalName:)`/`@Relationship(originalName:)` and keep the old names as computed. Either works, as long as the existing on-device store migrates.)*
- **Uniqueness becomes the app's job.** Today `.unique` makes inserting an existing word an upsert, which would overwrite its study state. Every insert path (`WordSheet` ×2, `WordDetailView.commit`, `DeckView` seed and restore, `BreakUI` sets) must look up the word case-insensitively by `text` first and reuse it. One helper (e.g. `Word.find(_:in:)` / `Word.findOrInsert`) does this for all of them.

### 2. Store location and container

- The store moves to the App Group container (`group.<bundle id>`), using a `ModelConfiguration` with an explicit URL there and `cloudKitDatabase: .private("iCloud.<bundle id>")`.
- **No store-move code (Claude's call, from the builder check).** Switching to the friend's team changes the app's signing identity, so iOS won't install the new build over the old one. The old app must be deleted, and its store goes with it. The only existing data is the developer's, so the migration path is: export on the old build → delete the app → install under the new team → import. That makes the import the critical path: it must reproduce `createdAt`, FSRS state, curated edits, links, collections and orders exactly. `SchemaV1` starts from an empty store and needs no upgrade from the old unversioned store.
- **Never syncs:** the UI-test store (`-uiTestStore`, in memory) and `BreakUI` containers (in memory). **Debug flags that rewrite data (Claude's call):** `-seedDemo` and `-forgetDetails` open a separate `debug.store` file with `cloudKitDatabase: .none`, so they never touch the real store or iCloud. `-restoreWords` is removed: recovery now goes through the backup import. A debug flag must never push test data into the developer's real iCloud.
- Entitlements: iCloud (CloudKit, the container above), App Groups (the group above), and Background Modes → Remote notifications (so CloudKit pushes wake the app for changes). Added via `project.yml` (`entitlements:` on the Vocab target) and regenerated with XcodeGen.

### 3. Duplicate merge

Duplicates come from two devices adding the same word, or each creating Favorites, before they sync. A `StoreMerger` runs once at launch and again after each remote change (`NSPersistentStoreRemoteChange` / `ModelContext.didSave` from the sync context), debounced, and never touches words currently on screen (same rule as the details backfill, ADR 0008: skip `DeckView.onScreen`, re-check after).

**Words with the same `text` (case-insensitive):**
- The survivor is the one with the earliest `createdAt`, so deck order doesn't jump. The others are merged into it and then deleted.
- Collections: union. Links (`linksOut`/`linksIn`): union, re-pointed to the survivor, no self-links.
- Study state: take all FSRS fields (`stability`, `difficulty`, `due`, `lastReview`, `reps`, `lapses`) together from the copy with the latest `lastReview`. Never mix fields from different copies.
- `curatedData`, `mnemonic`, `detailsData`, `originData`, `quizData`: keep the survivor's if non-nil, else take the first non-nil from the others. *(Builder's call whether to add an `editedAt` to prefer the newer curated edit. Not required for V1, since true conflicts need two offline edits of the same new word.)*
- Custom orders (`WordCollection.wordOrder`, All-words order) key on `text`, so they need no rewrite.

**Favorites:** if more than one `isFavorites` collection exists, keep one (earliest `createdAt`, then the smallest persistent ID as a stable tie-break), union the words into it, delete the rest. `ensureDefaults(in:)` must not create a second Favorites while a sync may still be bringing one in. It only creates one when none exists locally, and the merger cleans up the race.

User collections with the same name are **not** merged. They may be intentional.

### 4. All-words order

`AllWordsOrder` (sort and custom order) moves from `UserDefaults` to `NSUbiquitousKeyValueStore`, mirrored to `UserDefaults` for offline and first launch, and observes external changes so the deck follows. It's per-person word data, so it syncs. Other settings stay device-local (non-goal).

### 5. Backup file (export and import)

**Format:** one UTF-8 JSON file, `Vocab-YYYY-MM-DD.json`:

```json
{
  "format": "vocab-backup",
  "version": 1,
  "exportedAt": "2026-12-10T12:00:00Z",
  "allWords": { "sort": "newest", "order": ["lambent", "..."] },
  "collections": [{ "name": "Favorites", "isFavorites": true, "createdAt": "...", "order": 0,
                    "colorKey": "", "sortKey": "newest", "wordOrder": [], "words": ["lambent"] }],
  "words": [{ "text": "lambent", "createdAt": "...", "senses": [ ... ], "details": { ... },
              "curated": { ... }, "origin": { ... }, "quiz": ..., "mnemonic": null,
              "links": ["luminous"],
              "study": { "stability": 0, "difficulty": 0, "due": "...", "lastReview": null, "reps": 0, "lapses": 0 } }]
}
```

The Data blobs are written as their decoded JSON objects, not base64, so the file is readable and survives future changes to the Swift types. Links are stored once per pair, by word text. Collections reference words by text.

**Export:** Settings → "Back up words" writes the file and opens the system share/save sheet (`fileExporter` or `ShareLink`), so it can go to Files, iCloud Drive or AirDrop.

**Import:** Settings → "Restore from backup" opens `fileImporter` for `.json`. Import **merges, never wipes**. Each word in the file goes through the same merge rules as §3 against what's already stored. Collections match by name (Favorites by `isFavorites`), and the file's words are added to them. The All-words order is taken from the file only if the store was empty. Afterwards a toast reports the result ("Restored 214 words"). An unknown `format` or a higher `version` is refused with a plain message, and nothing is written.

**Settings UI:** a new "Your words" section in `MenuView`, above "Dictionary", with two `MenuRow`s (outline SF Symbols, e.g. `square.and.arrow.up` and `square.and.arrow.down`), in today's row style, plus a one-line footer: "Your words sync with iCloud when you're signed in." No new components and no colour. This is small enough that no HTML exploration is needed.

### 6. Order of work

**The work is split in two stages (developer's decision).** It isn't settled yet whether the app launches from the friend's paid account or the developer's own. The iCloud container and App Group are permanent and owned by whichever account creates them, so nothing that creates them happens until that's decided.

**Stage A: now, on the current free team, no new entitlements.**

1. **Export, on today's model, shipped to the phone first.** The developer exports their real words before anything else changes. That file is the safety net for everything after.
2. Import (merge) and the duplicate merger's rules, used by import now and by sync later, plus unit tests for round-trip and merge rules.
3. Model changes, `SchemaV1`, migration plan, find-or-insert helper, word-page re-read before save, debug flags on `debug.store`. On this same team the existing store **upgrades in place** through SwiftData's lightweight migration from the unversioned store to `SchemaV1` (dropping a unique constraint, adding defaults, making relationships optional). Verified on the phone with counts against the export; if it fails, delete, reinstall and import.

**Stage B: once the launch account is decided.**

4. Team switch, entitlements (iCloud, App Groups, remote notifications), App Group store location. On the phone: export, delete, install under the launch team, import. Verified: all words, collections, edits and study state present, with counts compared against the export.
5. Turn on CloudKit, run the merger on remote changes, and sync the All-words order (needs the iCloud entitlement). Verified across two devices.

Both stages end with their ADR and checklist updates.

### 7. Verification

- **Unit tests:** add a `VocabTests` unit-test target (Swift Testing) using an in-memory container. Cover export→import round trip (every field, links, collections, orders), import into a non-empty store (merge rules, Favorites), the duplicate merger (word, Favorites, FSRS taken whole from the latest review), and find-or-insert on every path.
- **On the phone:** word counts and a spot check of curated words, links and due dates before the export and after the import under the new team. Delete and reinstall: words come back from iCloud. Export, delete, reinstall with iCloud off for Vocab, import: words come back from the file.
- **Two devices:** add, edit, study and delete on one and see the change on the other, including the same new word added on both while offline (merged to one). The second device is **a simulator (developer's decision)**, signed into the same iCloud account. Ask before booting it, boot it only for this test, and delete it and its files afterwards.
- **Debug flags:** run `-uiTestStore`, `BreakUI` and `-seedDemo` and confirm nothing reaches iCloud (CloudKit Console shows no new records).

### 8. Records to update

- New ADR `0023-icloud-sync-and-backup.md`: the choices above (CloudKit private DB, App Group location, merge rules, backup format, what never syncs).
- ADR 0008: `Word.text` is no longer unique in the store; uniqueness is enforced by find-or-insert plus the merger; the Favorites guarantee now includes merging duplicates; the All-words order lives in iCloud key-value storage.
- `app/README.md`: signing needs the paid team; entitlements.
- `docs/pre-launch-checklist.md`: add "Deploy the CloudKit schema to Production" under release steps; tick #26/#27 when done.

## Left to the builder

- How the optional relationships are wrapped (§1).
- The `StoreMerger`'s triggering mechanism and debounce, within the rules above.
- Whether export uses `fileExporter` or `ShareLink`.
- Toast wording beyond the example, within `DESIGN.md` and today's toasts.
- Exact unit-test layout.
