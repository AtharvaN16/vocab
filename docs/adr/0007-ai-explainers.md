# 0007. AI explainers, templates and word origins

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/Explainers.swift`, `app/Vocab/AIProviders.swift`, `app/Vocab/MenuView.swift`, `app/Vocab/Origin.swift`, `app/Vocab/TemplateAnswers.swift`, `app/Vocab/WordDetailView.swift`

## Context

AI answers come from one `Explainer` interface with three engines: the user's own cloud API key, Apple Foundation Models on device, and templates. The product must stay free to run and work offline, and small models need guarding against refusals and invented facts. A blind benchmark on 2026-12-04 (262 answers per engine, graded against Wiktionary) found Apple's on-device model usable 64% of the time against 94% for a small cloud model (Groq gpt-oss-20b). It did worst at find-a-word (31%) and origins (43%).

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### AI explainers

- **AI is one interface with swappable engines.** `Explainer` hides the user's cloud key (`CloudExplainer`), Apple Foundation Models (on device) and templates (no AI) behind one streaming API, so engines compare like for like on the same prompts. (`Explainer`, `Engine.resolve(_:)`)
- **Bring your own key comes first; on-device is the fallback.** Automatic uses the user's API key when one is saved, then Apple's on-device model, then (Debug only) the bundled Groq key, then templates. The order follows the 2026-12-04 benchmark: the on-device model is too weak to be the main engine, but it beats templates for people with no key. (`Engine.resolve(_:)`)
- **Five providers behind one `CloudExplainer`.** OpenAI, Google Gemini, Groq and OpenRouter share the OpenAI chat-completions format (Gemini through its OpenAI-compatible endpoint). Anthropic uses its Messages API with `x-api-key` and `anthropic-version`. Answers are fetched whole, not streamed, because Ask reveals words on its own schedule anyway. (`Provider`, `CloudExplainer.respond(instructions:prompt:)`)
- **Models come from the provider, not a hard-coded list.** Once a key is entered, Settings fetches the provider's model list, drops non-chat models (audio, image, embedding, guard and so on) and picks a cheap, fast default (a "mini", "haiku" or "flash" model, or gpt-oss-20b). Hard-coded defaults go stale as providers retire models; `Provider.fallbackModel` is used only before a list has loaded. (`AIConfig.models(_:key:)`, `Provider.preferred(in:)`)
- **Long model lists get a search page, short ones a menu.** OpenRouter (hundreds of models), and any provider with more than 20, opens a Settings page with a search field and a lazy list; shorter lists stay in a system menu on the Model row. The fetched list lives in `ModelCatalog`, owned by `MenuView`, so leaving for the search page and coming back doesn't fetch it again. (`MenuView.modelsPage`, `APIKeySection`, `ModelCatalog`)
- **Keys live in the Keychain, one per provider.** Saved with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, so they don't sync or restore to another device. Switching provider keeps each key. A key saved under the old UserDefaults `groqKey` moves to the Keychain on first read. (`KeyStore`)
- **The engine's stored raw value stays `groq`.** `Engine.cloud` keeps the raw value `"groq"` so existing settings and the UI tests' `-engine groq` launch argument still pick the cloud engine. (`Engine`)
- **A rejected key is named as such.** 401, 403, and Gemini's 400 "API key not valid" all say the provider didn't accept the key; 429 says it is rate-limited. (`CloudExplainer.check(_:data:provider:)`)
- **Find-a-word uses a plain `word | gloss` line format, not a schema.** Every engine can produce it without structured-output support, and complete lines can be parsed while the answer still streams. (`FindWordPrompt`, `FindWordPrompt.parse(_:complete:)`)
- **No API key ships in an app.** The bundled Groq key comes from app/.env through Base.xcconfig into Info.plist and is read only under `#if DEBUG` (Release blanks it). (`AIConfig.bundledGroq`)
- **The cloud model is an escalation whenever there is a key.** `Engine.cloud()` returns the user's key, or in Debug the bundled one. It is used for asks that need more than the on-device model knows (word origins, and retries after a failure) and returns nil otherwise, so those asks stay with the selected engine. (`Engine.cloud()`, `WordDetailView.writeWithAI(_:)`)

### Template answers

- **Template answers never claim more than the dictionary says.** With no model, Ask's default questions are answered only from the word's Wiktionary senses and relations, and say so when data is missing rather than invent it. They use the pill markup: `[[word]]` for a related word, `{{add}}` to end an example sentence. (`TemplateAnswers`)
- **Default questions are matched by keyword, not exact text.** `kind(for:)` looks for quiz/synonym/sentence/conversation so rewording a preset in `AskView.wordPresets` doesn't silently send it to the plain explainer. (`TemplateAnswers.kind(for:)`)
- **Write with AI fails immediately on the template engine.** Templates write canned answers, not words or definitions, so Generate goes straight to failure when the resolved explainer is `TemplateExplainer`. (`WordDetailView.writeWithAI`)

### Etymology

- **Origin is last and AI-written on request from Wiktionary.** The Origin section is always last; its text is written by AI only when asked, from Wiktionary's etymology. (`WordDetailView.chunks`)
- **Origin section layout.** A sentence or two in the page type with root words in full ink, then "Same root" and those words as pills that behave like synonym pills but link one way. Empty, it says so with Write with AI. In edit mode the text is a row (tap to rewrite, trash to remove), the pills are removable, and Write with AI rewrites the whole origin, text and same-root words. Same-root words say nothing when there are none; the origin above them stands. (`WordDetailView.originView`, `WordDetailView.pills`)
- **Unclosed `*root*` markup stays plain.** Root words are marked with asterisks; an odd count (one deleted while rewriting) leaves the last part unbolded rather than turning the rest of the text bold. (`WordDetailView.originText`)
- **Roots come from Wiktionary, never the model's memory.** The origin prompt is given Wiktionary's etymology when there is one. (`WordDetailView.writeWithAI`, `OriginPrompt`)
- **A retry with a dictionary history uses a retell-only prompt (now the silent second try, [ADR 0055](0055-ai-failures-and-origin-trail.md)).** `retellInstructions` tells the model to use only what the dictionary history says and add nothing from memory, so the answer needs nothing from the model's own memory of the word; the first-try prompt still allows confident knowledge when no history exists. (`OriginPrompt.retellInstructions`)
- **An origin that is empty or a refusal discards the whole answer.** When the model gives no root or talks about itself ("I am not aware of its origin"), parsing returns nil so Generate says it couldn't, and the same-root words that came with it are not trusted either. (`OriginPrompt.parse(_:word:)`)
- **"Of unknown origin" is a real etymology and passes; a bare UNKNOWN or a first-person sentence is a refusal.** The model is told to reply ORIGIN: UNKNOWN when it has no root, so that exact token (ignoring asterisks and punctuation) is a refusal, as are phrases like "not aware", "don't know", "as an AI", " me " and " my ". (`OriginPrompt.isRefusal(_:)`)
- **A first-person "I" is detected only as "I'm", "I've" or "I" before a lowercase word.** A regnal "Henry I." and words like "Italian" must not count as the model speaking for itself, so a plain search for "I" was rejected. (`OriginPrompt.isRefusal(_:)`)
- **Origin parsing tolerates the decoration small models add around labels.** A bullet, number or heading mark before the label ("- ORIGIN:", "1. ORIGIN:", "## ORIGIN:") and bold around it ("**ORIGIN:**", "**ORIGIN**:") are stripped, but asterisks in the value itself are kept because they mark the *root* words. (`OriginPrompt.value(of:in:)`)

- **In the Menu only the chosen engine shows its subtitle (2026-12-20).** The other rows show just the name, so the list reads as one choice with its explanation; the change is instant like every selection. VoiceOver still reads each row's subtitle as its hint. (`MenuView.engineRow`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
