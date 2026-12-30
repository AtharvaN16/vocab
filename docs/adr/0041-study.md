# 0041. Study: what is due, ten new words a day, and a quiz without AI

- Status: Accepted
- Date: 2026-12-24
- Code: `StudyPlan`, `MeaningQuiz`, `QuizFeed.start(queue:pool:explainer:save:)`, `QuizRowPlan`, `StudyLiftOverlay`, `DeckView.openStudyLift(on:)`, `DeckView.chooseQuiz(_:all:)`, `DeckView.studyDoneText(_:)`

## Context

Study put every new word in one session, so a big import gave a session nobody could finish. Nothing said how much was waiting. The quiz needed an AI key, and most people will not have one. The user agreed to the changes on 2026-12-24 (`docs/explorations/ia-flows.html`).

## Decisions

- **Words to review come first, then at most ten new words a day.** Reviews go by due date, new words newest first, because those are the ones the reader still remembers saving. Ten is a guess, not a measured number; it is one constant. (`StudyPlan.newPerDay`)
- **The limit is counted per language.** Ten new English words do not use up the day for Spanish.
- **A new word counts when it is first graded, in either mode.** The count sits in `UserDefaults` for the current day only, so it needs no change to the word model. It is not in the backup and does not sync.
- **"Study everything anyway" ignores the limit,** but the words it starts still count.
- **The number of due words is not shown before a session.** Until 2026-12-30 it stood beside both names in the study fan. Study now opens as a card from a collection row ([ADR 0063](0063-word-cards.md)), and that card has the title, the name and two keys only. The deck never had the number.
- **When only the limit is in the way, the done card says so.** "Every word is scheduled for later" would be false.
- **Without an AI key the quiz asks for the word that fits a meaning.** The card shows the meaning; the options are the reader's own words in the same language. Same part of speech first, then any, then antonyms. Synonyms, linked words and words with a meaning that shares half its longer words are left out, because they could also be right. (`MeaningQuiz`)
- **The meaning never shows the answer.** The first use of the word becomes the blank and any other use becomes "…". (`MeaningQuiz.masked(_:word:)`)
- **After an answer the tile shows an example, not the meaning again.** Without an example the tiles keep their height. (`QuizRowPlan`, `grows`)
- **The quiz without AI starts at once.** There is nothing to wait for, so there is no glow. The first question is made at the tap and the rest just after the opening.
- **`-noQuizAI` turns the quiz AI off in debug builds,** because they carry the bundled key and would otherwise never show the meaning quiz.
- **With a key, a word that AI cannot do gets a meaning question.** It used to be skipped or dropped. After a provider error the rest of the session uses meaning questions and does not call the provider again. Phrases are asked this way too.
- **Meaning questions are not stored on the word.** They cost nothing to make, and fresh ones follow the current word list.

## Consequences

A quiz needs at least one possible wrong answer. With none, the toast says "Quiz needs more words".
