# 0025. Privacy manifest

- Status: Accepted
- Date: 2026-12-11
- Code: `app/Vocab/PrivacyInfo.xcprivacy`
- Issue: [#29](https://github.com/AtharvaN16/vocab/issues/29)

## Context

App Store Connect rejects an upload whose binary calls a "required reason" API without a privacy manifest (ITMS-91053), and the manifest's collected-data list should match the App Store privacy answers. The file is a property list, so its reasons live here rather than in comments ([0001](0001-no-comments-in-source.md)). The format follows t2s_reader's manifest, with entries checked against Vocab's own binary.

## Decisions

- **Only UserDefaults is declared, reason `CA92.1`** (the app's own settings: appearance, AI engine, the All words order and so on, through `@AppStorage` and `UserDefaults`). A Release build's binary, including the statically linked `VoiceGlowKit`, was checked for the other categories (file timestamps, disk space, system boot time, active keyboards) and calls none of them. `CACurrentMediaTime` is not in Apple's list.
- **No tracking.** No advertising, analytics, crash-reporting SDK, account or cross-app identifier; `NSPrivacyTrackingDomains` is empty.
- **Two collected types, both not linked to the user and used only for app functionality.** Apple counts data as collected when a third party can keep it longer than it takes to answer the request.
  - *Search history*: every word looked up or added is sent to Wiktionary (Wikimedia keeps request logs).
  - *Other user content*: Ask questions, the word and its definitions go to the AI provider the user picked with their own key (Groq, OpenAI, Anthropic, Gemini, OpenRouter). Providers keep API requests for a while for abuse checks. Apple's on-device model sends nothing.
  Declaring both is the honest reading; leaving them out risks a review rejection and a wrong App Store label.
- **Not declared: dictation and iCloud.** Speech recognition is Apple's own service, and iCloud sync (Stage B, [0024](0024-icloud-sync-and-backup.md)) stores words in the user's private iCloud database, which the developer can't read.
- **App Store privacy answers:** Data Not Linked to You → Search History, Other User Content (App Functionality). Data Used to Track You → none.

## Consequences

Revisit this file when the app gains: a bundled or hosted AI key, crash reporting or analytics, accounts, or a new required-reason API. The offline dictionary download ([#34](https://github.com/AtharvaN16/vocab/issues/34)) will likely check free space before writing, which needs Disk space with reason `E174.1`. To re-check a build: `strings -a Vocab.app/Vocab | grep -E "systemUptime|volumeAvailableCapacity|fileModificationDate|activeInputModes"` and `nm -u Vocab.app/Vocab | grep -E "stat|mach_absolute_time|NSUserDefaults"`.
