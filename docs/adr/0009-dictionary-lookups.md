# 0009. Dictionary lookups, inflections and sense ranking

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Tools/checks/LookupCheck.swift`, `app/Vocab/Models.swift`, `app/Vocab/SenseRanker.swift`, `app/Vocab/Wiktionary.swift`, `app/Vocab/WordDetailView.swift`, `app/Vocab/WordDetails.swift`, `app/Vocab/WordLookup.swift`, `app/Vocab/WordSheet.swift`

## Context

Definitions come live from Wiktionary (CC BY-SA 4.0) and are cleaned and ranked on device so the first sense shown is the one a reader most likely wants. A typed inflection or variant spelling resolves to its headword before lookup.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Dictionary lookups

- **Heading lines with `##` sub-senses are marked `isGroup`.** The REST definition feed flattens such a heading into one long combined definition; the tag lets ranking recognise it. (`SenseTag.isGroup`)
- **Details come from wikitext plus a server-side render.** Structured fields (IPA, syllables, relations, labels) are read from the English section's wikitext; the etymology and usage prose are rendered by Wiktionary's `action=parse` so templates come out as text. (`Wiktionary.details(for:)`)
- **Etymology and usage render in one request.** They are joined around a `VOCABSECTIONBREAK` marker paragraph and split apart after cleaning, instead of two parse calls. (`Wiktionary.render(etymology:usage:title:)`)
- **Form bodies escape "+" as %2B.** `URLComponents.percentEncodedQuery` leaves "+" unescaped, but `application/x-www-form-urlencoded` decodes it as a space. (`Wiktionary.render(etymology:usage:title:)`)
- **References are stripped before rendering.** Footnotes render as "[1]" in the text plus a citation list after it; `<ref>`, `<references/>` and `{{reflist}}` are removed. (`Wiktionary.stripReferences(_:)`)
- **Only the first hyphenation is kept.** `{{hyphenation}}` separates alternatives with an empty argument. (`WikitextEntry.structured`)
- **Register labels come from the first (main) sense only.** Later senses often carry "archaic" or "rare", which would mislabel the word as a whole. (`WikitextEntry.registerLabels`)
- **Etymology uses the first section only, minus template lines that render as tables or images** (`{{ety`, `{{root`, `{{was wotd`, `{{wikipedia`, files/images, `{{rfe`, `{{PIE word`). (`WikitextEntry.etymologyWikitext`)
- **An `{{ety...}}` tree template carrying `text=` is kept**, because it writes the etymology out as prose. (`WikitextEntry.etymologyWikitext`)
- **`|tree=1` is removed before rendering.** It draws the etymology as a diagram, which flattens to noise; the `text=` prose stays. (`WikitextEntry.etymologyWikitext`)
- **The template scanner steps inside non-matching templates (advance 2, not past the template)**, so templates nested in other templates are still found. (`WikitextEntry.templates(in:named:)`)
- **Relation items are split on commas.** Some lists put alternative spellings in one item ("cost cutting,cost-cutting"). (`WikitextEntry.terms(_:)`)
- **Definitions come live from English Wiktionary under CC BY-SA 4.0.** This is the proof-of-concept path; the shipped app should prefer the downloadable offline dictionary. Attribution and share-alike obligations apply to anything shown or stored from it. (`Wiktionary`)
- **Every Wikimedia request sends `Vocab/<version> (<contact URL>)` as User-Agent.** Wikimedia policy requires name/version plus a contact URL; otherwise requests fall to the 10 req/min tier. (`Wiktionary.userAgent`)
- **`clean` drops embedded `<style>`/`<script>` blocks and bare `.mw-parser-output {...}` CSS before stripping tags.** Wiktionary HTML embeds them, and some saved senses already contain the CSS without its tags. (`Wiktionary.clean(_:)`)
- **Held words fetch the whole entry at once.** Definitions (with examples) and the page's synonyms/antonyms are fetched side by side, so the new card is complete before it's ever opened. (`WordDetailView.add`)
- **Inflections save their base word.** An inflection ("plural of mystery") has no meanings of its own, so the base word it points to is saved instead (if the base isn't itself an inflection), and the pill's word in this list is renamed to the base; the renamed pill arrives already added and folded and waits for its card. (`WordDetailView.add`, `WordDetailView.commit`)
- **The rest of the Wiktionary entry is saved with the word.** `WordDetails` (sense labels and more) is fetched alongside the senses and stored on the new `Word`, so its card and page rank senses once and never re-rank later. (`WordSheet.details`, `SearchWordStage.details`)
- **Fetch sense labels before showing the definition.** `SearchWordStage.load` awaits `Wiktionary.details` with the lookup; without the labels an obsolete sense can lead ("quaint": "cunning, crafty"), and the card and its page would swap it out later. (`SearchWordStage.load()`)
- **Templates are stripped innermost first, but a non-gloss definition keeps its text.** Nested templates are removed from the inside out until none remain; `{{n-g|…}}` (and its aliases ng, ngd, non-gloss, non-gloss definition) is the sense's own wording, so it is unwrapped to its text instead of removed, since removing it would drop the sense's text. (`WikitextEntry.plain(_:)`)

### Word lookup and inflections

- **An inflection becomes the word it inflects; a spelling variant keeps the spelling searched.** "brambles" is shown and saved as bramble, but "colour" stays colour while showing the main spelling's definitions: a variant is the same word in the user's spelling, not another word. Only `.inflection` hops rename the headword. (`WordLookup.headword`, `Wiktionary.resolve(_:)`)
- **A searched word follows pointer entries to the entry with the meanings, at most three hops.** An inflection with no meaning of its own goes to the word it inflects ("brambles", "went", "mice"), a variant to the main spelling's definitions, chains are followed (variant of an inflection) but capped at three hops with a visited set so a cycle can't loop, and a hop whose page is missing or empty stops at the last good entry. An inflection with a meaning of its own stays ("glasses": spectacles; "colours": a ship's flag). (`Wiktionary.resolve(_:)`)
- **A capitalised page that only points elsewhere gives way to its lowercase twin.** "Brambles" is only the plural of the surname Bramble; typed with a capital, the exact page is kept only if it has a sense that isn't a form-of pointer, otherwise the lowercase page is used, and the capitalised page only if no lowercase one exists. Definitions and details for each page are fetched side by side. (`Wiktionary.page(_:)`, `Wiktionary.load(_:)`)
- **Redirect only when the main sense points elsewhere and no own meaning of the same part of speech is strong enough to keep the entry.** "glasses" keeps spectacles (a noun beside "plural of glass"), but "ran" (verb: simple past of run) doesn't stay for a sailing noun from an unrelated etymology; counting own meanings of any part of speech kept such words wrongly. Abbreviation-type pointers (`.other`) never redirect, and the target is the first named word that isn't the page itself. (`Wiktionary.target(of:)`, `SenseRanker.isOwnMeaning(_:tags:)`)
- **The main sense is the first one that isn't a symbol, letter or number entry.** Wiktionary lists language codes and symbols first for some words ("ran": ISO 639-3 code for Riantana), which would hide the form-of sense; senses whose part of speech is in `SenseRanker.noisePOS` are skipped. (`Wiktionary.target(of:)`)
- **"colours" stays colours.** It is not only the plural/variant of colour: it means a ship's or regiment's flag in its own right, so the lookup keeps it as the headword; the live check `LookupCheck` pins this alongside "glasses", "data", "spirits" and "left". (`LookupCheck.main()`)
- **Form-of pointers are read from the links Wiktionary's templates render, not from the wording.** Each `form-of-definition-link` wraps a link to the target's page, which names the target exactly (with spaces and percent-encoding undone, namespaced links skipped); matching the definition text was the earlier approach and remains only as a fallback for old senses. (`FormOf`, `Wiktionary.formOf(html:text:)`)
- **Misspellings are treated as inflections.** A "misspelling of" entry belongs to the word it points at, so it redirects and renames the headword like an inflection rather than keeping its spelling like a variant. (`FormOf.Kind.inflection`, `Wiktionary.formKind(_:)`)
- **Old-fashioned, rare and non-standard spellings are treated as inflections too.** "Archaic / obsolete / dated / rare / uncommon / nonstandard spelling of" redirects and renames, so searching *flabergast* saves *flabbergast*: nobody learning a word wants its outdated spelling, and keeping it broke the example highlight. Regional and alternative spellings ("British spelling of", "Alternative spelling of", "Alternative form of") still keep the spelling searched, as *colour* does. (`Wiktionary.formKind(_:)`)
- **Abbreviations, clippings and contractions never redirect.** Their pointer kind is `.other`: they are words in their own right, so lookup keeps them as searched. (`FormOf.Kind.other`, `Wiktionary.target(of:)`)
- **Pointer targets keep the order the definition names them.** "ax and axe" yields [ax, axe]; lookup follows the first target that isn't the page itself, so the list must not be sorted or turned into a set. (`FormOf.targets`)
- **Narrowly labelled meanings don't keep an inflection as the headword.** Dialect, slang, fandom and regional labels (and set phrases, "in combination" / "in the form") mark a corner of the language: "mice" has a Bermudian sense "to be distracted" but still resolves to mouse. (`SenseRanker.narrow`, `SenseRanker.isOwnMeaning(_:tags:)`)
- **An own meaning keeps an inflection; without sense labels every meaning counts.** A sense counts if it isn't a pointer, a symbol-type part of speech, out of use or narrowly labelled ("glasses": spectacles; "data": recorded facts). When no labels are available the default is to keep the inflection rather than redirect on too little evidence. (`SenseRanker.isOwnMeaning(_:tags:)`)

### Sense ranking

- **The detail page leads with current, distinct senses, one per part of speech.** Senses labelled obsolete, archaic, dated, rare, nonstandard and similar are hidden, near-copies of a kept sense are dropped, at most `limit` (3) are shown, and every part of speech gets a slot after the main one. The rest stay one tap away. (`SenseRanker`, `SenseRanker.rank(_:tags:limit:)`)
- **Two definitions are one sense below embedding distance 0.5.** Checked on 19 words: true duplicates fell at 0.0-0.48 and distinct senses went as low as 0.53, so 0.5 splits them. (`SenseRanker.duplicateDistance`)
- **Ranking results are cached.** Ranking runs the NL sentence-embedding model, which takes hundreds of milliseconds, and views call it from `body` (every deck card). Measured on an iPhone 11 Pro: without the cache each collection toggle re-ran it for the card under the sheet, at 0.8-1.5s of main-thread time per tap. The cache is cleared past 500 entries. (`SenseRanker.cache`, `SenseRanker.rank(_:tags:limit:)`)
- **Redirect to a base form only when the first sense is a form-of pointer.** If Wiktionary's first sense only points at another form ("plural of mystery", "simple past and past participle of belie"), the word it points to is the base form. A rarer sense of the inflection itself ("mysteries: secret cults") doesn't keep it from redirecting, but a word that leads with a meaning of its own never redirects. (`SenseRanker.baseForm(of:)`)
- **The page keeps the sense labels it opened with.** Labels fetched while the page is open can drop obsolete senses and reorder the rest, which would swap the definitions under the reader; they are saved for the card and the next visit, and only take over now if they lead with the same definitions. (`WordDetailView.pageTags`, `WordDetailView.loadDetails`)
- **Details without sense labels are refetched once.** Details saved before sense labels existed (`senseTags == nil`) are fetched again on open; afterwards the saved copy is used. (`WordDetailView.loadDetails`)
- **Search's forming card leads with the ranked definition.** The entry's sense labels (`details.senseTags`) pick which definition the card leads with, so the card forms with the definition it will keep once saved. (`SearchWordStage.details`)
- **Search's card shows the ranker's top two senses.** Current senses that aren't near-copies, so a word searched for its second meaning ("sanguine": optimistic, not blood red) shows it; up to three are kept (`SenseRanker.different`), and the title counts them ([0037](0037-add-key.md)). (`SearchWordStage.load()`)
- **Only inflection and variant pointers are noise by kind; abbreviations fall back to the wording.** An `.other` pointer (abbreviation, clipping, contraction) names a word in its own right, so the parsed kind doesn't hide it; the `formOfWording` regex decides, as it did before links were read. (`SenseRanker.isNoise(_:)`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
