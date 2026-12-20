# 0031. Ask AI answers come back in parts (Page)

- Status: Accepted
- Date: 2026-12-14
- Code: `AskPage.swift` (`PageKind`, `PageAnswer.parse`, `PagePrompt`), `AskPageViews.swift` (`PageAnswerView`, `InlineHold`, `HoldSlot`, `PageText`, `WrittenText`, `AskQuiz`), `HoldToAdd.swift` (`HoldToAdd`, `HoldStyle`), `AskView.ask`, `AskView.pageActions`, `AskView.addWord`, `AskView.saveExample`, `TemplateAnswers`

## Context

Ask AI answered in free text with `[[word]]` and `{{add}}` pills. The user compared layouts in `docs/explorations/ask-answer-parts.html` and picked Page, refined it in `docs/explorations/ask-answer-page.html` over several rounds, then asked for every question type on the phone (2026-12-14).

## Decisions

- **The model replies in tagged lines, not prose.** `LEAD:`, `## Label`, `EX:`, `W: word | gloss`, `CMP: word | text`, `NOTE:` and, for quizzes, `Q:` / `O:` / `M:`. Each line is one part, so a partial stream can be shown line by line: only finished lines are parsed until the stream ends. Untagged lines become plain notes, so a model that ignores the format still shows something.
- **One prompt per question type** (`PageKind`: use, compare, synonyms, sentences, quiz, origin, general, open), chosen from the question's words. Origin reuses `OriginPrompt`, or the word's saved origin with no AI call at all. Find questions keep `FindWordPrompt` and show as word rows.
- **The quiz's correct option comes first from the model and is moved client-side** to a spot fixed by the question, so where the right answer sits never depends on the model.
- **Long press adds; tap opens.** Every pill is the word page's `HoldToAdd`, moved to its own file with an `inline` size (36 pt, 26 pt key) beside the word page's `big` one. Holding adds the word (Wiktionary lookup) or the example (to the word's first meaning); tapping opens the word stage or the forming card. The forming card now saves the example too, where before it only marked the pill.
- **A pill inside a sentence is a placeholder image in the text** (`HoldSlot`), with the real pill laid over it from `Text.LayoutKey`. The placeholder keeps its first width, so the text never reflows when the pill folds to "Added". A word joiner keeps the last word and the pill on one line.
- **The quiz follows the word page's motion:** options enter like `RedoPills`, unchosen ones fade into the fog in place (`QuizFog`: 8 pt blur, 0.45 s ease-in-out, no blur with Reduce Motion), the kept ones slide together (`strongEaseOut(0.45)`) and change colour at once, the answer writes into a blank as wide as the longest option, and each meaning writes in under its pill with `WordHighlight` timing (0.18 s, then 0.12 s apart). Next sits on the right as a raised key and shows 0.5 s after the pick.
- **The lead comes first.** It writes in word by word (`WrittenText`, the word page's timing), and the blocks after it wait until its words have started (`leadHold`: word count × 0.02 s − 0.08 s), then stagger in. Reduce Motion fades text in over 0.2 s instead of writing it.
- **Next ignores taps while the question swaps,** so a double tap never skips a question.
- **Quiz colours, the hold ring and the mint key live in `Theme`** (`quizRight`, `quizWrong`, `holdRing`, `addKey`, `addTick`, `raisedTop`, `raisedBottom`).

## Consequences

`StreamingAnswer` and `AnswerFormat` no longer render Ask answers; they stay until nothing else needs them. Word follow-ups now rotate through six questions (adding synonyms and origin), three at a time.
