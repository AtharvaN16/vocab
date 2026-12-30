# Describe a collection: test with real AI word lists

2026-12-28. 10 requests to openai/gpt-oss-20b on Groq. Words checked in the dictionary, 50 in one request. Graded by hand by one grader (Claude), not blind. The meaning on the card was chosen automatically: the dictionary meaning closest to the AI's own short meaning.

| Description | Asked | Got | Fit | Loose | Wrong | Right meaning | Seconds | Tokens |
|---|---|---|---|---|---|---|---|---|
| words used in British slang | 30 | 30 | 28 | 1 | 1 | 28 | 2.75 | 2235 |
| words used in British slang (More options) | 10 | 10 | 10 | 0 | 0 | 10 | 2.03 | 2045 |
| Gen Z slang | 30 | 28 | 25 | 3 | 0 | 24 | 1.83 | 1764 |
| insults from Shakespeare's time | 20 | 20 | 15 | 1 | 4 | 16 | 2.07 | 1745 |
| words to describe a person who talks too much | 20 | 20 | 19 | 1 | 0 | 19 | 1.54 | 1304 |
| beautiful words about light and darkness | 20 | 20 | 17 | 3 | 0 | 16 | 1.51 | 1442 |
| words wine critics use | 20 | 20 | 20 | 0 | 0 | 14 | 1.52 | 1380 |
| words that make me sound smart in meetings | 20 | 20 | 18 | 2 | 0 | 18 | 1.36 | 1310 |
| how I feel when I miss my old life | 20 | 20 | 17 | 3 | 0 | 19 | 1.93 | 1649 |
| Total | | 188 | 169 | 14 | 5 | 164 | | |

One more list failed: "words to describe a person who talks too much" gave 2 words of 20 (2.71 s) with the first instructions, which said to give fewer words rather than weak ones. The instructions below gave 20. The other lists used the first instructions.

## Instructions that worked for the failed list

```
You build a word list for a vocabulary app from the user's description. List {n} different English words that fit it. The user wants to learn, so mix words most people know with richer, less common ones, and use nouns, adjectives and verbs where they fit. Every word must be real, be listed in a dictionary, and fit the description. Prefer single words; use a short fixed phrase only when it is itself a dictionary entry. Give the form a dictionary lists: nouns singular, verbs without "to". No names of people, places or brands. Think of at least {n} words before you answer. Output one per line, exactly as: word | meaning. The meaning is plain English, under 8 words, and says what the word means in this description. No numbering, no title, no other text.
```

## words used in British slang

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| mate | close friend (British | A friend, usually of the same sex |  |
| knackered | very tired, exhausted | Tired or exhausted |  |
| brolly | umbrella (informal | altform brelly |  |
| git | idiot, fool | A silly, incompetent, stupid, or annoying person (usually a man) |  |
| gutted | deeply disappointed | Deeply disappointed or crushed, as by defeat, failure, or loss; let down |  |
| plastered | very drunk | cap drunk, intoxicated |  |
| barmy | insane, crazy | Crazy, mad; also, eccentric, odd, strange |  |
| chuffed | very pleased, proud | Very pleased or satisfied; delighted |  |
| gobsmacked | astonished, amazed | flabbergasted, astounded, speechless, overawed |  |
| blimey | expression of surprise | Used to express anger, excitement, surprise, surprise, etc |  |
| wanker | contemptible person | An annoying person |  |
| cheers | thanks or good luck | Thank you |  |
| loo | toilet | A toilet: a fixture used for urination and defecation |  |
| telly | television | Television |  |
| skint | out of money, broke | Having insufficient or no money; broke, penniless |  |
| arse | buttocks | A person's buttocks; the bottom, the backside. Also: the anus; the rectum |  |
| fag | cigarette | A cigarette |  |
| bog | toilet (slang | A place to defecate: originally specifically a latrine or outhouse but now used for any toilet |  |
| pants | poor quality, bad | Of inferior quality, rubbish |  |
| snog | kiss passionately | To kiss passionately |  |
| nonsense | rubbish, lies | To make nonsense of; | does not fit, wrong meaning |
| bloody | strong emphasis, adjective | use, Used to express, express anger, anger, annoyance, or shock, shock, or for emphasis |  |
| prat | fool, idiot | A fool, contemptible person |  |
| chunder | vomit, throw up | To throw up, to vomit, particularly from excessive alcohol consumption |  |
| quid | pound sterling (£ | Pound (currency). usually used with a whole number of pounds |  |
| sod | idiot, contemptible person | expression of annoyance | wrong meaning |
| biscuit | cookie | A small, flat, baked good which is either hard and crisp or else soft but firm; a cookie | loose fit |
| wally | foolish person | A fool |  |
| nutter | crazy person | An eccentric, insane, crazy or reckless person |  |
| bloke | man, fellow | A fellow, a man; especially an ordinary man, a man on the street |  |

## words used in British slang (More options)

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| chav | a young lower class person | A working-class youth, especially one associated with aggression, poor education, and a perceived "common" taste in clot |  |
| tosser | a foolish or annoying person | An objectionable person, often somewhat obnoxious in demeanour |  |
| gob | mouth or to eat | The mouth |  |
| dosh | money | U money |  |
| blag | obtain by trickery | To obtain (something) for free, particularly by guile or persuasion |  |
| suss | figure out or understand | To discover, infer or figure out |  |
| wank | masturbate, informally | To masturbate |  |
| shag | have sex | To have sex |  |
| plonk | cheap, low quality wine | Cheap or inferior everyday wine |  |
| nosh | food or to eat | To eat a snack or light meal |  |

## Gen Z slang

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| clout | social influence or status | Influence or effectiveness, especially political |  |
| ghost | disappear from contact | In the form be ghost: not present or involved; absent, gone | wrong meaning |
| savage | harsh or ruthless behavior | Brutal, vicious, or merciless |  |
| bet | agreement or confirmation | Expression of general agreement or acceptance |  |
| shade | subtle disapproval | Subtle insults |  |
| flex | show off | To flaunt one's superiority; to show off |  |
| lit | exciting or fun | cap exciting, captivating; fun |  |
| fam | close friends | A term of endearment between friends; derived from "family" but not used between relatives |  |
| sus | suspicious or untrustworthy | Suspicious; having suspicions or questions |  |
| yeet | throw or express excitement | To throw (something) with great force; to hurl |  |
| slay | succeed or impress | To amaze, stun, or otherwise incapacitate by excellence; to excel at something |  |
| fire | excellent or hot | Amazing; excellent |  |
| drip | fashionable style | Style; swagger; fashionable and/or expensive clothing |  |
| noob | inexperienced person | Someone who is obsessed with something; a nerd | loose fit, wrong meaning |
| stan | support fanatically | To act as a stan (for); to be an obsessive fan (of) |  |
| cap | lie or exaggeration | A lie or exaggeration |  |
| lowkey | quietly or secretly | altsp low-key | wrong meaning |
| salty | bitter or upset | Irritated, annoyed, angry, bitter, especially out of resentment, intolerance, or hatred |  |
| shook | shocked or surprised | Shaken up; rattled; shocked or surprised |  |
| simp | overly affectionate towards someone | To be especially deferential to and emotionally vulnerable with a woman, often with the intent of receiving sexual grati |  |
| woke | aware of social issues | Alert, aware of what is going on, or well-informed, especially of racial and other social justice issues |  |
| vibe | overall atmosphere | An atmosphere or aura felt to belong to a person, place or thing |  |
| wavy | cool or smooth | U cool and fashionable |  |
| buzz | hype or excitement | A rush or feeling of energy or excitement; a feeling of slight intoxication | loose fit, wrong meaning |
| snack | attractive person | A very sexy and attractive person |  |
| dope | excellent or cool | Amazing; cool | loose fit |
| extra | over the top or dramatic | Over the top; going beyond what is normal or appropriate, often in a dramatic manner |  |
| cringe | embarrassing or uncomfortable | To experience an inward feeling of disgust, embarrassment, or fear; to feel very embarrassed |  |

## insults from Shakespeare's time

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| scullion | lowly servant, contemptible person | A servant from the lower classes |  |
| knave | dishonest man, scoundrel | A tricky, deceitful fellow; a dishonest person |  |
| cad | unscrupulous man, scoundrel | A caddis (caddisfly larva) | does not fit, wrong meaning |
| bawd | prostitute, low woman | A lewd person |  |
| wretch | miserable person, worthless | An unpleasant, annoying, worthless, or despicable person |  |
| villain | wicked person, scoundrel | rfc-sense A vile, wicked person |  |
| bastard | illegitimate child, scoundrel | Of or like a bastard illegitimate human descendant | wrong meaning |
| fop | foolish dandy, vain man | A vain man; a dandy |  |
| canker | contemptible person, worm | A worm or grub that destroys plant buds or leaves; cankerworm | loose fit, wrong meaning |
| dunce | foolish, ignorant person | An unintelligent person |  |
| tart | woman of loose morals | Any woman with loose sexual morals | does not fit |
| cretin | idiot, foolish person | An idiot | does not fit |
| miser | stingy, greedy person | A person who is wretched or despicable; a wretch | wrong meaning |
| rascal | mischievous scoundrel, rogue | A dishonest person; a rogue, a scoundrel, a trickster |  |
| scamp | mischievous child, scoundrel | A mischievous person, especially a playful, impish youngster | does not fit |
| rogue | unscrupulous person, scoundrel | A scoundrel, rascal or unprincipled, deceitful, and unreliable person |  |
| churl | rude, ill‑mannered person | A rough, surly, ill-bred person; a boor |  |
| gull | easily deceived person | One easily cheated; a dupe |  |
| imp | mischievous child, troublemaker | A mischievous child |  |
| bitch | harassing woman, contemptible | A promiscuous woman, slut, whore |  |

## words to describe a person who talks too much

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| chatty | talks a lot | Of a person, chatting a lot or fond of chatting |  |
| garrulous | excessively talkative | cap excessively or tiresomely talkative |  |
| loquacious | speaks too much | Talkative; chatty |  |
| voluble | quick to talk | Fluent or having a ready flow of speech |  |
| talkative | likes to speak | Tending to talk a lot |  |
| verbose | uses many words | Containing or using more words than necessary; long-winded, wordy. century 17 |  |
| wordy | uses many words | Using an excessive number of words |  |
| babbler | one who talks excessively | Someone who babbles |  |
| chatterbox | someone who talks a lot | One who chats or talks to excess |  |
| blabbermouth | person who talks too much | A person who talks excessively |  |
| windbag | talker who uses empty words | Someone who talks excessively |  |
| bloviate | talk loudly and at length | To speak or discourse at length in a pompous or boastful manner |  |
| blather | speak nonsense | Foolish or nonsensical talk |  |
| yak | talk too much | To talk, particularly informally but persistently; to chatter or prattle |  |
| ramble | speak aimlessly | To move about aimlessly, or on a winding course | wrong meaning |
| prattle | talk in a childish way | Silly, childish talk; babble |  |
| jabber | talk rapidly | To talk rapidly, indistinctly, or unintelligibly; to utter gibberish or nonsense |  |
| blatherer | person who blathers | One who blathers |  |
| rant | speak at length angrily | To speak or shout at length in uncontrollable anger | loose fit |
| chatter | talk frequently and loudly | Talk, especially meaningless or unimportant talk |  |

## beautiful words about light and darkness

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| luminescence | glowing light emitted by substance | Any emission of light that cannot be attributed merely to the temperature of the emitting body |  |
| radiance | bright shining light | The quality or state of being radiant; shining, bright or splendid |  |
| gloaming | twilight, evening light | Twilight, as at early morning (dawn) or (especially) early evening; dusk |  |
| dusk | evening darkness after sunset | The time after the sun has set but when the sky is still lit by sunlight; the evening twilight period |  |
| dawn | first light of morning | The morning twilight period immediately before sunrise |  |
| obscurity | lack of light or clarity | Darkness; the absence of light |  |
| penumbra | partial darkness around shadow | A partially shaded area around the edges of a shadow, especially an eclipse |  |
| incandescence | glowing heat‑light from hot object | the emission of visible light by a hot body |  |
| ember | glowing coal or small fire | A piece of coal or wood glowing by heat; a hot coal |  |
| nebula | luminous gas cloud in space | A cloud in outer space consisting of gas or dust (e.g. a cloud formed after a star explodes) | loose fit |
| shadow | darkness cast by object | An area protected by an obstacle (likened to an object blocking out sunlight) | wrong meaning |
| glimmer | brief flicker of light | A flash of light |  |
| glint | quick flash or sparkle | To flash or gleam briefly |  |
| aurora | natural light display at poles | The dawn or early morning light itself; the first light of day | wrong meaning |
| ebony | dark, black wood | A deep, dark black colour | loose fit |
| obsidian | volcanic glass, dark | A slightly bluish black, the color of obsidian glass | loose fit, wrong meaning |
| nocturne | musical piece evoking night | A work of art relating or dedicated to the night | wrong meaning |
| starlight | light from stars | Light emitted from stars |  |
| moonlight | light from moon | The light reflected from the Moon, which seems to emanate from it |  |
| twilight | dimming light at sunset | The time when said light is visible; the period between daylight and darkness |  |

## words wine critics use

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| aroma | scent of wine | A smell; especially a pleasant, spicy or fragrant one |  |
| bouquet | complex aroma | An arrangement or bunch of cut flowers; a nosegay | wrong meaning |
| body | weight of wine | Comparative viscosity, solidity or substance (in wine, colours etc.) |  |
| tannin | astringent compound | Tannic acid or any of its derivatives |  |
| finish | lingering aftertaste | Aftertaste |  |
| structure | wine's balance | A set along with a collection of finitary functions and relations | wrong meaning |
| complexity | multiple flavors | That which is and renders complex; intricacy; complication |  |
| vivacity | lively spirit | The quality or state of being vivacious |  |
| elegance | refined quality | A refinement or luxury |  |
| opulence | luxurious richness | U ostentatious display of wealth and luxury; plushness |  |
| terroir | environmental influence | The complete set of local conditions in which a particular wine or family of wines is produced, including soil type, wea |  |
| vintage | harvest year | To harvest (grapes) | wrong meaning |
| palate | taste perception | Taste or flavour, especially with reference to wine or other alcoholic drinks |  |
| acidity | sharpness of flavor | Sourness; tartness; sharpness to the taste |  |
| sweetness | sugar level | The condition of tasting sugary or tasting as if sugary, from either sugar or another sweet-tasting substance |  |
| dryness | absence of sugar | A lack of moisture | wrong meaning |
| texture | mouthfeel | A tissue | wrong meaning |
| balance | harmony of elements | Apparent harmony in art (between differing colours, sounds, etc.) |  |
| depth | richness | Lowness in tone | wrong meaning |
| aftertaste | lingering flavor | The persistence of the taste of something no longer present |  |

## words that make me sound smart in meetings

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| synergy | collaborative interaction that enhances performance | Benefits resulting from combining different groups, people, objects or processes |  |
| leverage | use something to one's advantage | To use; to exploit; to manipulate in order to take full advantage (of something) |  |
| paradigm | model or typical example | An example serving as the model for such a pattern; an exceptionally good or prototypical example of a pattern or group |  |
| catalyst | something that accelerates change | Something that encourages progress or change |  |
| framework | structured plan or system | An established and structured system of rules and principles used for analyzing and describing the structure of a langua | wrong meaning |
| optimization | process of improving efficiency | The design and operation of a system or process to make it as good as possible in some defined sense |  |
| scalability | capacity to grow or expand | The property of being scalable |  |
| initiative | new project or action plan | A new development; a fresh approach to something; a new way of dealing with a problem |  |
| benchmark | standard for comparison | A standard by which something is evaluated or measured |  |
| milestone | significant event or goal | An important event in a person's life or career, in the history of a nation, in the life of some project, etc |  |
| deliverable | item or outcome to hand over | The tangible end product; that which will be delivered |  |
| ROI | return on investment measurement | initialism of return on investment | loose fit |
| KPI | key performance indicator | initialism of key performance indicator | loose fit |
| touchpoint | point of interaction with stakeholders | A point where things touch | wrong meaning |
| granularity | level of detail or precision | The condition of being granular |  |
| streamline | make a process more efficient | To simplify or organize a process in order to increase its efficiency |  |
| facilitate | help make something easier | To make easy or easier |  |
| synthesize | combine ideas into a whole | To combine two or more things to produce a new product |  |
| articulate | express clearly and effectively | To speak clearly; to enunciate |  |
| mitigate | reduce risk or negative impact | To reduce, lessen, or decrease and thereby to make less severe or easier to bear |  |

## how I feel when I miss my old life

| Word | AI says | Card would show | Notes |
|---|---|---|---|
| nostalgia | longing for past life | A bittersweet yearning for the things of the past |  |
| longing | desire for old life | An earnest and deep, not greatly passionate, but rather melancholic desire |  |
| wistfulness | bittersweet yearning for former life | The state or characteristic of being wistful |  |
| melancholy | sad reflection on past | That causes or invokes sadness; sad-looking |  |
| homesickness | missing familiar old life | The characteristic of being homesick; a strong, sad feeling of missing one's home (and often left-behind loved ones, suc |  |
| regret | sorrow for past choices | Emotional pain on account of something done or experienced in the past, with a wish that it had been different; a lookin |  |
| sorrow | deep sadness about former life | unhappiness, woe |  |
| yearning | intense longing for old life | A wistful or melancholy longing |  |
| ache | feel strong missing | To suffer pain; to be the source of, or be in, pain, especially continued dull pain; to be distressed | wrong meaning |
| pine | long for past life | To long, to yearn so much that it causes suffering |  |
| long | desire for past life | To await, aspire, desire greatly (something to occur or to be true) |  |
| yearn | intense longing for former life | A strong desire or longing; a yearning, a yen |  |
| reminisce | recall old life with sadness | To recall the past in a private moment, often fondly or nostalgically |  |
| lament | express sorrow for lost life | To express great sorrow or regret over; to bewail |  |
| mourn | grieve past life | To express sadness or sorrow for; to grieve over (especially a death) |  |
| reflect | think about old life sadly | To think seriously; to ponder or consider | loose fit |
| miss | feel absence of old life | To become aware of the loss or absence of; to feel the want or need of, sometimes with regret; to feel sadness at the ab |  |
| grieve | feel deep loss of past life | To experience grief |  |
| recollect | remember past life | To recall; to collect one's thoughts again, especially about past events | loose fit |
| remorse | regret over lost life | To experience remorse or sorrow; to regret | loose fit |
