# Measured — examples linked to meanings: one request per meaning vs a letter in the reply

Date: 2026-12-11. Script: `app/Tools/checks/ExampleLinkBench.swift`, compiled with `app/Vocab/Curated.swift` and `app/Vocab/ExampleLinking.swift`:

```
swiftc -parse-as-library app/Vocab/Curated.swift app/Vocab/ExampleLinking.swift app/Tools/checks/ExampleLinkBench.swift -o "$TMPDIR/bench"
GROQ_API_KEY=… "$TMPDIR/bench"
```

Generator: Groq `openai/gpt-oss-20b`, the app's default cloud model. Judge: Groq `openai/gpt-oss-120b`, asked with the app's own `MeaningPrompt` which meaning each sentence uses. The planned judge, `llama-3.3-70b-versatile`, is no longer served on this account. 20 words with 2–3 written-out meanings each, 49 meanings in all, one run.

Status: **passes the bar, indicative on quality.** One run per path, one generator, one judge model, and no human labels. The judge is a model too, so "judge agrees" means a second model reads the sentence the same way. It doesn't prove the sentence is right.

## Summary

| Path | Sentences kept | Linked | Headword in raw lines | Judge agrees | Empty replies | Failed calls |
| --- | --- | --- | --- | --- | --- | --- |
| New: one request per meaning | 49/49 | 100% | 100% | 96% (47/49) | 0 | 0 |
| Old: letter in the reply | 40/40 | 100% | 100% | 100% (40/40) | 0 | 0 |

Pass bar (new linked = 100%, judge agrees ≥ 90%): **met.**

What this does and doesn't show:

- **The old path didn't lose letters here.** With 2–3 meanings, gpt-oss-20b put a valid letter on every sentence. The orphaned examples seen on the phone (2026-12-10) therefore came from cases this run didn't cover: a word with one meaning, where the model has no reason to write "(a)"; another engine, such as Apple's on-device model or a bring-your-own-key provider; or examples made before the word had meanings. The new path rules out all three by construction, because the link comes from the request, and `Curated.normalized` covers examples stored without one. This run doesn't measure how often those cases happen.
- **The new path covers every meaning the app picks. The old path covers the ones the model picks.** On 3-meaning words, the old path wrote two sentences for the meanings the model chose. The new path writes for the meanings with the fewest examples, so a neglected meaning gets filled.
- **Asking for a specific meaning is harder, and agreement dropped from 100% to 96%.** Both misses are hard asks: the narrower sense of *perspicuous* (of a person) and the noun sense of *gall* (impudence). The generator wrote the verb *galled* anyway. Given a free choice, the old path probably picks the easier sense, so its 100% is partly a choice effect.

## Per word

| Word | Meanings | New kept | New judge agrees | Old linked | Old judge agrees |
| --- | --- | --- | --- | --- | --- |
| gander | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| perspicuous | 2 | 2/2 | 1/2 | 2/2 | 2/2 |
| sanguine | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| cleave | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| sanction | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| temper | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| bank | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| fast | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| quail | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| mercurial | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| buffet | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| bolt | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| cardinal | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| founder | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| compound | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| entrance | 2 | 2/2 | 2/2 | 2/2 | 2/2 |
| pitch | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| spare | 3 | 3/3 | 3/3 | 2/2 | 2/2 |
| gall | 2 | 2/2 | 1/2 | 2/2 | 2/2 |
| harbor | 2 | 2/2 | 2/2 | 2/2 | 2/2 |

| Path | Sentences kept | Linked | Headword in raw lines | Judge agrees | Empty replies | Failed calls |

## Failures (all of them)

1. *perspicuous*, asked (b) "of a person, able to express things clearly"; the judge read (a): "Her perspicuous manner cut through the jargon, making the debate accessible." This is arguably right either way, since "manner" sits between the two senses.
2. *gall*, asked (a) "bold, impudent behaviour"; the judge read (b): "He galled the captain by refusing to follow orders." This is a real miss: the verb sense was used despite "Do not use these other meanings".
3. No third failure: the old path had none, and the new path had no empty replies, refusals or failed calls.

## Follow-ups not done

- Add one-meaning words and the Apple on-device engine to measure how often the old path dropped the letter. The new path no longer depends on it.
- If the noun/verb drift (*gall*) shows up on the phone, add the part of speech to `ExamplePrompt.user` (`CuratedSense.partOfSpeech` is often empty today).
