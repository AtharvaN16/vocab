# Architecture decision records

Why the code is the way it is. Source code carries no comments ([0001](0001-no-comments-in-source.md)),
so a non-obvious choice is recorded here, grouped by subject, and refers to code by symbol name.
Add or extend a record in the same commit as the code it explains.

| # | Record | Decisions |
| --- | --- | --- |
| 0001 | [No comments in source code](0001-no-comments-in-source.md) | — |
| 0002 | [Bottom sheet, header, edge fade and confirmation card](0002-bottom-sheet.md) | 32 |
| 0003 | [Fog backdrop](0003-fog-backdrop.md) | 30 |
| 0004 | [Motion timings and choreography](0004-motion-timings.md) | 37 |
| 0005 | [Swipe card gestures](0005-swipe-card-gestures.md) | 17 |
| 0006 | [Ask AI panel and streaming answer](0006-ask-ai-panel.md) | 48 |
| 0007 | [AI explainers, templates and word origins](0007-ai-explainers.md) | 17 |
| 0008 | [Data model and backfill](0008-data-model.md) | 24 |
| 0009 | [Dictionary lookups, inflections and sense ranking](0009-dictionary-lookups.md) | 41 |
| 0010 | [Island search, Search key and dictation](0010-search-and-dictation.md) | 39 |
| 0011 | [Reordering, menu and editors](0011-reordering-and-editors.md) | 27 |
| 0012 | [Pills, buttons, icons, sparkle and toasts](0012-pills-buttons-icons.md) | 34 |
| 0013 | [Forming card, dust and grain effects](0013-shaders.md) | 50 |
| 0014 | [Debug tooling](0014-debug-tooling.md) | 16 |
| 0015 | [Deck, delete, page close and study](0015-deck.md) | 73 |
| 0016 | [Card face, heart, tilt and light](0016-card-face-and-heart.md) | 70 |
| 0017 | [Word detail page](0017-word-detail-page.md) | 58 |
| 0018 | [Word page edit mode and Write with AI](0018-word-page-edit-mode.md) | 47 |
| 0019 | [Theme, colour and type](0019-theme-and-type.md) | 26 |
| 0020 | [Section motifs](0020-section-motifs.md) | 26 |
| 0021 | [Pronunciation and respelling](0021-pronunciation.md) | 19 |
| 0022 | [Quiz: "which word fits" from your own words](0022-quiz.md) | 40 |
| 0023 | [Examples linked to meanings](0023-examples-linked-to-meanings.md) | 13 |
| 0024 | [Backup file, SchemaV1 and the road to iCloud sync](0024-icloud-sync-and-backup.md) | 32 |
| 0025 | [Privacy manifest](0025-privacy-manifest.md) | 5 |
| 0026 | [Dark mode only](0026-dark-only.md) | 4 |
| 0027 | [Privacy policy, terms and support pages](0027-legal-pages-and-support-links.md) | 4 |
| 0028 | [Pinch to Collections (Stack)](0028-pinch-to-collections.md) | 25 |
| 0029 | [The word list behind the cards key (Morph)](0029-counter-word-list.md) | 10 |
| 0030 | [Nothing moves under the finger; closing never eats taps](0030-jumps-and-interruptions.md) | 7 |
| 0031 | [Ask AI answers come back in parts (Page)](0031-ask-answers-in-parts.md) | 8 |
| 0032 | [Word page stack (was Stack + Edge)](0032-word-page-stack-edge.md) | 14 |
| 0033 | [Lessons: a collection that teaches the deck's gestures](0033-gesture-lessons.md) | 9 |
| 0034 | [Tappable root word on the search card](0034-tappable-root-word.md) | 7 |
| 0035 | [Deck keys: cards, shuffle, practice](0035-deck-keys.md) | 24 |
| 0036 | [Words in other languages](0036-words-in-other-languages.md) | 57 |
| 0037 | [Add key and definitions on the search card](0037-add-key.md) | 14 |
| 0038 | [Opening the word page from the deck](0038-word-page-opening.md) | 13 |
| 0039 | [Language collections, and Back to Collections](0039-language-collections.md) | 11 |
| 0040 | [Saving a word](0040-saving-a-word.md) | 8 |
| 0041 | [Study: due words, ten new a day, quiz without AI](0041-study.md) | 13 |
| 0042 | [First start: a word first, then the lessons](0042-first-start.md) | 10 |
| 0043 | [Word page: one card, tabs below](0043-word-page-cards-and-tabs.md) | 20 |
| 0044 | [Lasting IDs: daily word list, collection IDs, forgotten places](0044-lasting-ids.md) | 13 |
| 0045 | [Word page: the tab names move under a still tile](0045-tab-row-still-tile.md) | 14 |
| 0046 | [Word page: one Related card, in colour, and words added on it](0046-related-words-card.md) | 20 |
| 0047 | [Word page: the Generate light runs up the card and opens the text](0047-generate-light.md) | 26 |
| 0048 | [Word page: a pile of small cards](0048-word-page-pile.md) | 30 |
| 0049 | [Word page: soft pictures instead of a live blur, and no page rebuild on a tap](0049-soft-pictures.md) | 13 |
| 0050 | [Search: a missing word can be looked up](0050-word-not-found.md) | 12 |
| 0051 | [Word page: an open card goes back under its neighbours](0051-pile-way-back.md) | 11 |
| 0052 | [Word page: the other cards make room for the open card](0052-pile-make-room.md) | 9 |
| 0053 | [Word page: a long fade under the word and at the bottom](0053-pile-long-fade.md) | 8 |
| 0054 | [Collections: describe the words and get a whole set](0054-describe-a-collection.md) | 24 |
| 0055 | [Word page: AI failures and the origin trail](0055-ai-failures-and-origin-trail.md) | 9 |
| 0056 | [The round keys at the top are transparent white](0056-clear-top-keys.md) | 6 |
| 0057 | [Word page: the next and the previous card wait at the edges](0057-pile-neighbours.md) | 13 |
| 0058 | [Word page: small pills in the pile, tiles on the open card](0058-plain-words-in-the-pile.md) | 12 |
| 0059 | [Back Tap: search a word from any app](0059-back-tap-search.md) | 8 |
| 0060 | [Word page: the cards go under the word](0060-cards-go-under-the-word.md) | 7 |
| 0061 | [Pull to save: the row takes the card](0061-card-pull-landing.md) | 15 |
| 0062 | [Word page: the word stands in a grey light and goes into the header](0062-word-in-the-light.md) | 23 |
| 0063 | [The word list as small cards, and Collections two pinches away](0063-word-cards.md) | 24 |
