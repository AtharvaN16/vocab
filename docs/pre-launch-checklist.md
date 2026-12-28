# Pre-launch checklist

Everything that must be done or decided before Vocab goes to the App Store.
Each app item has an issue labelled [`pre-launch`](https://github.com/AtharvaN16/vocab/issues?q=label%3Apre-launch).
Tick an item when its issue is closed.

## 1. Protect people's words

- [x] **Version the data model**: freeze today's models as V1 and add a migration plan, so updates can't crash on launch or lose words. [#27](https://github.com/AtharvaN16/vocab/issues/27) Done 2026-12-11: `SchemaV1`, ready for iCloud ([ADR 0024](adr/0024-icloud-sync-and-backup.md)).
- [ ] **Backup and restore**: file export/import, iCloud sync, or both. Decide before freezing V1, because iCloud limits the model. [#26](https://github.com/AtharvaN16/vocab/issues/26) Backup file done 2026-12-11; iCloud sync waits on choosing the launch team (Stage B in [ADR 0024](adr/0024-icloud-sync-and-backup.md)).

## 2. Required to ship

- [ ] **App icon** (light, dark, tinted). [#25](https://github.com/AtharvaN16/vocab/issues/25)
- [x] **Privacy manifest** (`PrivacyInfo.xcprivacy`). [#29](https://github.com/AtharvaN16/vocab/issues/29) Done 2026-12-11 ([ADR 0025](adr/0025-privacy-manifest.md)).
- [x] **Offline dictionary**: build it or hide the Settings row. [#34](https://github.com/AtharvaN16/vocab/issues/34) Done 2026-12-11: hidden in release builds; the download itself is post-launch.

## 3. First impressions

- [ ] **AI setup in release builds**: say when answers are templates and offer one way to add a key. [#30](https://github.com/AtharvaN16/vocab/issues/30) Parked 2026-12-11; hosted AI with a free daily allowance and a Pro tier, costs and free startup credits are in [research](research/2026-12-11-hosted-ai-and-startup-credits.md).
- [ ] **First launch**: teach the swipes and help add a first word. [#31](https://github.com/AtharvaN16/vocab/issues/31)

## 4. Reasons to come back

- [ ] **Study reminders**: daily "N words due" notification, maybe a widget later. [#28](https://github.com/AtharvaN16/vocab/issues/28)
- [ ] **Save from other apps**: share sheet from Safari, Books, Kindle. [#32](https://github.com/AtharvaN16/vocab/issues/32)
- [ ] **Study progress**: words learned and reviews, kept small and quiet. [#33](https://github.com/AtharvaN16/vocab/issues/33)

## 5. App Store and release steps

No issues for these. Do them in the last week. Publishing steps, in order, for whoever publishes: [HANDOFF.md](HANDOFF.md).

- [ ] Release build checked: `scripts/release_check.sh` passes (no Groq key, no debug flags or `BreakUI`, privacy manifest and icon bundled, export compliance declared; all passed 2026-12-11), then a Release build used on the phone.
- [ ] Version set to 1.0 (`MARKETING_VERSION` in `app/project.yml`, now 0.1).
- [ ] TestFlight build installed and used for a few days.
- [ ] Privacy policy, terms and support pages live at `antar.dev/rune/{privacy,tos,support}` (drafts in `docs/legal/`, [ADR 0027](adr/0027-legal-pages-and-support-links.md)); dates set; privacy and support URLs entered in App Store Connect. `release_check.sh` fails until all three answer.
- [ ] App Store privacy answers match the privacy manifest: Data Not Linked to You → Search History, Other User Content; no tracking ([ADR 0025](adr/0025-privacy-manifest.md)).
- [ ] Listing: name, subtitle, description, keywords, category, age rating.
- [ ] Screenshots for the required iPhone sizes.
- [ ] Wiktionary CC BY-SA 4.0 credit still shown in the app (Settings, About, Licenses; [ADR 0050](adr/0050-word-not-found.md)).
- [ ] Deploy the CloudKit schema to Production in the CloudKit Console (once sync is on).
- [ ] `dev` merged into `main` and the release tagged.
