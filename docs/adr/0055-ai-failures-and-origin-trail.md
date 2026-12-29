# 0055. Word page: AI failures and the origin trail

- Status: Accepted
- Date: 2026-12-28
- Code: `app/Vocab/SectionAI.swift`, `app/Vocab/OriginTrail.swift`, `app/Vocab/Origin.swift`, `app/Vocab/Explainers.swift`, `app/Vocab/WordDetailView.swift`

## Context

A failed Generate said "Couldn't generate any. Try again." for every cause, and Try again sent the same prompt, usually to the same model. With no key and no Apple Intelligence it could never work. The origin of "techiness" came out as "techy + -ness", because that is the dictionary's whole entry and the prompt forbids inventing another root.

## Decisions

- **One silent second try, matched to the cause.** An unusable answer is asked again with the reason and the rejected answer in the prompt. A rate limit, a dropped connection or a silent server gets the same prompt after 1.5 s. No connection, no engine and a rejected key are not retried. No second try starts once the first took 20 s. (`AIRun.answer`, `AIFailure.move`)
- **Apple's on-device model is the backup, except for origins and a rejected key.** Origins were its weak spot in the benchmark of ADR 0007, and a hidden bad key would never get fixed. The first cause stays the one shown. (`AIRun.answer`)
- **The line names the cause and offers what helps.** Try again, Add a key, Check it, add your own. When two tries gave nothing usable there is no Try again. Closing Settings clears the key messages. (`InlineGenerate.Failure`)
- **An origin can always come from the dictionary.** When the AI fails and a history exists, "use the dictionary's" saves the history as the origin, with no AI. The reconstruction asterisk becomes `∗`, because `*` marks root words. (`OriginTrail.dictionaryText`)
- **Origins follow the word's parts.** A history that only splits the word or shortens another leads to that word's own history, up to three steps, until one names a language or says the origin is unknown. All steps go into the prompt. (`OriginTrail.follow`)
- **An origin that names no language is rejected when the trail reached one.** It is asked again with the retell instructions. (`OriginTrail.shallow`)
- **An origin with no history is not asked twice.** Pushing a model that said it does not know invites an invented root. (`AIAsk.Fix.stop`)
- **Synonym and antonym prompts hold the word's meanings, and the suggestions already on the page.** Without them the model guessed the meaning, and repeated suggestions that were then thrown away. (`RelatedPrompt.user`)
- **`-fakeAIFail offline|busy|key|none|silent` shows each failure in Debug without a request.** (`FailingAI`)

## Consequences

This replaces the retry rules for the word page in ADR 0007. A second try costs one more request on the user's key. Origins already saved keep their text until they are removed and generated again.
