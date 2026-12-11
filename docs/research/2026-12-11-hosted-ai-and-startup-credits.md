# Hosted AI, a Pro tier, and free startup credits

- Date: 2026-12-11
- Status: parked. Revisit before launch, together with [#30](https://github.com/AtharvaN16/vocab/issues/30) (AI setup in release builds).
- Prices and programs change often; re-check every number here before acting on it.

## The problem

Debug builds bundle a Groq key, so Ask always works on the developer's phone. Release builds can't ship a key (anyone can pull it out of the app and spend it). Without a key, an iPhone without Apple Intelligence (iPhone 15 Pro and older) falls back to template answers, which look like a weak AI with no explanation.

## How apps give users AI

The app sends the question to a small server run by the developer; the server adds the secret key and forwards it to the AI provider. Pieces:

- **Server:** a Cloudflare Worker (free up to 100,000 requests a day, then $5/month). About a day of work.
- **Abuse protection:** Apple App Attest, so only the real app on a real iPhone can call the server, plus a daily limit per device.
- **Pro purchase:** StoreKit in-app purchase or subscription. Needs a paid developer account (ties to the launch-team decision in [ADR 0024](../adr/0024-icloud-sync-and-backup.md)). Apple keeps 15% under the Small Business Program (proceeds under $1M a year).
- **Privacy:** questions would then pass through our own server, so the privacy manifest and [ADR 0025](../adr/0025-privacy-manifest.md) need updating.

## Cost

Groq `openai/gpt-oss-20b` (the model that scored 94% usable in the 2026-12-04 benchmark): about $0.075 per million input tokens and $0.30 per million output tokens. One Ask is roughly 800 tokens in and 500 out.

| Usage | Cost |
| --- | --- |
| One question | about $0.0002 |
| Heavy user, 20 questions a day | about $0.12 a month |
| 1,000 users, 10 questions a day each | about $60 a month |

## Suggested model

- **Free:** about 5 AI questions a day through our server; Apple's on-device model on phones that have it; anyone can still add their own key.
- **Pro** (around $2.99 a month or $19.99 a year): unlimited AI, plus the AI-heavy features (quiz, generating examples).

This would also settle #30: new users get real answers at once, and the daily limit leads to Pro instead of a confusing "add a key" message.

## Free credits

Big credits ($100k and up) go to startups with investors. Realistic for a self-funded solo developer:

| Program | Credit | Conditions | Fit |
| --- | --- | --- | --- |
| [AWS Activate Founders](https://aws.amazon.com/startups/credits) | $1,000, sometimes up to $5,000 | Self-funded, a working company website, AWS account with billing on, founded within 10 years | Good: since May 2026 credits also pay for third-party models on Bedrock ([announcement](https://aws.amazon.com/aws-startups/learn/aws-activate-credits-now-accepted-for-third-party-models-on-amazon-bedrock/)) |
| [Microsoft for Startups Founders Hub](https://learn.microsoft.com/en-us/startups/benefits/technical-benefits/technical-benefits-overview) | Starts at $1,000, unlocks in steps up to $150,000 | No funding needed; software product; for-profit | Good: Azure OpenAI and select Foundry models. Direct OpenAI credits are no longer part of it ([Q&A](https://learn.microsoft.com/en-us/answers/questions/2275712/is-openai-credits-available-as-part-of-startup-ben)) |
| [Google for Startups, Start tier](https://cloud.google.com/startup/pre-funded?hl=en) | $2,000 for 1 year | Founded within 24 months, "planning to seek venture funding", working MVP | Unclear whether this tier covers Gemini API calls |
| [Groq for Startups](https://groq.com/groq-for-startups) | $10,000, expires after 90 days | Invite only; sources disagree on whether it is still running | Worth one email to startups@groq.com, since the app already uses Groq |

Not a fit now:

- **OpenAI and Anthropic:** credits only through partner investors; Anthropic's own startup cohort is reported full.
- **[Cloudflare for Startups](https://cloudflare.com/startups/):** no longer covers Workers AI for new startups. Its free Workers plan is still fine for the server itself.
- **[Gemini free tier](https://ai.google.dev/gemini-api/docs/pricing):** meant for testing, low limits, and Google may use free-tier prompts to improve its models. Not acceptable for users' questions.

## If this is picked up

1. Apply to AWS Activate Founders and Microsoft Founders Hub near launch (credits expire in 3–12 months). Email Groq.
2. Keep `gpt-oss-20b` wherever the credits are, so answer quality matches the benchmark. Confirm it is offered on Bedrock and Azure first.
3. Needs first: a Vocab website (also required by App Store Connect for the support URL), ideally an email at that domain, and a business name.

Sources: [Groq pricing](https://www.morphllm.com/groq-pricing), [gpt-oss-20b price tracker](https://computeprices.com/providers/groq/models/gpt-oss-20b), [Apple Small Business Program](https://developer.apple.com/app-store/small-business-program/), [credits by funding stage](https://www.layer3labs.io/guides/ai-startup-credit-programs), [credit programs compared](https://thegrantindex.com/guides/free-ai-credits-for-startups/), [Groq program status](https://guptadeepak.com/startup-offers/programs/groq-startups).
