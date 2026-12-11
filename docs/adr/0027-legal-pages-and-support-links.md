# 0027. Privacy policy, terms and support pages

- Status: Accepted (pages drafted, not yet live)
- Date: 2026-12-11
- Code: `app/Vocab/SupportLinks.swift`, `app/Vocab/MenuView.swift`, `scripts/release_check.sh`
- Pages: [privacy](../legal/privacy.md), [terms](../legal/terms.md), [support](../legal/support.md)

## Context

App Store Connect needs a privacy policy URL and a support URL, and App Review wants the privacy policy reachable inside the app (guideline 5.1.1 (i)) and a way to contact the developer (1.5). t2s_reader (Merlin) solved this with pages on the Antar Labs site, `antar.dev/merlin/{privacy,tos,support}`, linked from an About section in Settings.

## Decisions

- **Same shape as Merlin: `antar.dev/rune/{privacy,tos,support}`.** The texts are drafted in `docs/legal/` from Merlin's live pages, cut to what Rune does: no account, purchases, analytics or crash reporting. They are published in the Antar Labs website repo, not from here. If Rune launches under another publisher, change the name, address, email and the three URLs together.
- **The privacy policy names every place data goes**: Wiktionary for lookups, the AI provider of the user's own key, Apple for server dictation when on-device isn't available. It matches the privacy manifest ([0025](0025-privacy-manifest.md)); change both together.
- **Settings ends with About**: Privacy Policy, Terms of Use and Support open in Safari, with the version under them so a support email can name it. (`SupportLinks`, `MenuView.aboutLink`)
- **`release_check.sh` fails until every `SupportLinks` URL answers 200**, so a build can't ship pointing at missing pages.

## Consequences

Before launch: publish the three pages, set their dates, and enter the privacy and support URLs in App Store Connect. Add a purchases section to the terms before selling anything in the app, and an iCloud line to the privacy policy when sync ships.
