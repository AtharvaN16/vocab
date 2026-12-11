# 0026. Dark mode only

- Status: Accepted
- Date: 2026-12-11
- Code: `INFOPLIST_KEY_UIUserInterfaceStyle` in `app/project.yml`, `VocabApp`, `MenuView`

## Context

The app leans on glows, shimmer, fog and lit motifs: the Horizon band, the Ask halo and rim, the island lamp, the AI sparkle. They are drawn as light on a dark page. In light mode the same effects turn into washed-out or grey smudges, so every one needed its own light-mode values and a second round of checks on the phone. The user called it "double code" (2026-12-10): each change had to be tuned and checked twice.

## Decisions

- **The app is always dark.** `UIUserInterfaceStyle = Dark` in the generated Info.plist forces dark for the whole app, including the launch screen, sheets, alerts and the keyboard, whatever the phone's own setting is.
- **The Appearance setting is gone.** The System / Light / Dark picker is removed from the menu, and so is the `Appearance` type. Any value an old build saved under the `appearance` key is no longer read.
- **New work is designed and checked in dark only.** A colour no longer needs a separate light value.

- **No light values remain in the code (cleanup, 2026-12-11).** Every light/dark pair became its dark value alone: `Theme.grey(_:)` replaces the `dynamic(light:dark:)` pairs, `Theme.aiGlowHex` and `Theme.aiGlow` are single palettes, and `SectionMotif`, `CollectionColor`, `Accent`, the raised keys and pills, the card heart and the card light keep only their dark tones. `colorScheme` is no longer read anywhere, and the `.environment(\.colorScheme, .dark)` overrides (island panel, island paper, `CircleKey`'s dark cross-fade, `InkOnDark`) are gone because the whole app is already dark. What you see on screen didn't change. `Accent.motifGradient` still starts from the old light-mode deep tone (`motifDeep`), because that's what dark mode drew.

## Consequences

Bringing light mode back would mean designing every colour again from scratch; the old light values exist only in git history (before this ADR). Supersedes the light-mode parts of DESIGN.md's colour rules.
