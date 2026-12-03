# 0007. AI explainers, templates and word origins

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/Explainers.swift`, `app/Vocab/Origin.swift`, `app/Vocab/TemplateAnswers.swift`, `app/Vocab/WordDetailView.swift`

## Context

AI answers come from one `Explainer` interface with three engines: Apple Foundation Models on device, a cloud model when a key is set, and templates. The product must stay free to run and work offline, and small models need guarding against refusals and invented facts.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### AI explainers

- **AI is one interface with swappable engines.** `Explainer` hides Apple Foundation Models (the shipping, on-device engine), Groq (cloud, testing) and templates (no AI) behind one streaming API, so engines compare like for like on the same prompts. (`Explainer`, `Engine.resolve(_:groqKey:groqModel:)`)
- **Find-a-word uses a plain `word | gloss` line format, not a schema.** Every engine (Apple, Groq, any future one) can produce it without structured-output support, and complete lines can be parsed while the answer still streams. (`FindWordPrompt`, `FindWordPrompt.parse(_:complete:)`)
- **Groq is for testing only; no API key ships in an app.** The bundled key comes from app/.env through Base.xcconfig into Info.plist and is read only under `#if DEBUG` (Release blanks it), and Automatic falls back to Groq only in Debug builds. (`GroqExplainer`, `GroqExplainer.bundledKey`, `Engine.resolve(_:groqKey:groqModel:)`)
- **Testing with Groq stays free.** Groq's free tier covers its whole catalogue, rate-limited per model, so any model can be picked for testing at no cost; the default is `openai/gpt-oss-20b`. (`GroqExplainer.defaultModel`)
- **The cloud model is an escalation, available whenever there is a key.** `Engine.cloud` returns Groq when a key exists: one typed in Settings (any build) or, in Debug, the bundled one. Unlike `Engine.resolve`, whose Automatic fallback to Groq is Debug-only, it is not gated on `#if DEBUG`; it is used only for asks that need more than the on-device model knows (word origins, and retries after a failure) and returns nil otherwise, so those asks stay with the selected engine. (`Engine.cloud(groqKey:groqModel:)`, `WordDetailView.writeWithAI(_:)`)

### Template answers

- **Template answers never claim more than the dictionary says.** With no model, Ask's default questions are answered only from the word's Wiktionary senses and relations, and say so when data is missing rather than invent it. They use the pill markup: `[[word]]` for a related word, `{{add}}` to end an example sentence. (`TemplateAnswers`)
- **Default questions are matched by keyword, not exact text.** `kind(for:)` looks for quiz/synonym/sentence/conversation so rewording a preset in `AskView.wordPresets` doesn't silently send it to the plain explainer. (`TemplateAnswers.kind(for:)`)
- **Write with AI fails immediately on the template engine.** Templates write canned answers, not words or definitions, so Generate goes straight to failure when the resolved explainer is `TemplateExplainer`. (`WordDetailView.writeWithAI`)

### Etymology

- **Origin is last and AI-written on request from Wiktionary.** The Origin section is always last; its text is written by AI only when asked, from Wiktionary's etymology. (`WordDetailView.chunks`)
- **Origin section layout.** A sentence or two in the page type with root words in full ink, then "Same root" and those words as pills that behave like synonym pills but link one way. Empty, it says so with Write with AI. In edit mode the text is a row (tap to rewrite, trash to remove), the pills are removable, and Write with AI rewrites the whole origin, text and same-root words. Same-root words say nothing when there are none; the origin above them stands. (`WordDetailView.originView`, `WordDetailView.pills`)
- **Unclosed `*root*` markup stays plain.** Root words are marked with asterisks; an odd count (one deleted while rewriting) leaves the last part unbolded rather than turning the rest of the text bold. (`WordDetailView.originText`)
- **Roots come from Wiktionary, never the model's memory.** The origin prompt is given Wiktionary's etymology when there is one. (`WordDetailView.writeWithAI`, `OriginPrompt`)
- **A retry with a dictionary history uses a retell-only prompt.** `retellInstructions` tells the model to use only what the dictionary history says and add nothing from memory, so the answer needs nothing from the model's own memory of the word; the first-try prompt still allows confident knowledge when no history exists. (`OriginPrompt.retellInstructions`)
- **An origin that is empty or a refusal discards the whole answer.** When the model gives no root or talks about itself ("I am not aware of its origin"), parsing returns nil so Generate says it couldn't, and the same-root words that came with it are not trusted either. (`OriginPrompt.parse(_:word:)`)
- **"Of unknown origin" is a real etymology and passes; a bare UNKNOWN or a first-person sentence is a refusal.** The model is told to reply ORIGIN: UNKNOWN when it has no root, so that exact token (ignoring asterisks and punctuation) is a refusal, as are phrases like "not aware", "don't know", "as an AI", " me " and " my ". (`OriginPrompt.isRefusal(_:)`)
- **A first-person "I" is detected only as "I'm", "I've" or "I" before a lowercase word.** A regnal "Henry I." and words like "Italian" must not count as the model speaking for itself, so a plain search for "I" was rejected. (`OriginPrompt.isRefusal(_:)`)
- **Origin parsing tolerates the decoration small models add around labels.** A bullet, number or heading mark before the label ("- ORIGIN:", "1. ORIGIN:", "## ORIGIN:") and bold around it ("**ORIGIN:**", "**ORIGIN**:") are stripped, but asterisks in the value itself are kept because they mark the *root* words. (`OriginPrompt.value(of:in:)`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
