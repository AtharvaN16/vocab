import pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here)); from marks import mark
css = re.search(r'<style>(.*?)</style>', (here.parent / 'p14' / 'page.src.html').read_text(), re.S)[1]
css = '\n'.join(l for l in css.split('\n') if l.startswith((':root', '* {', 'body {', '.scr', '.a {', '.status', '.g {', '.word', '.say', '.card', '.big', '.flag', '.well', '.chip', '.dots', '.tab', '.back')))
card = (here / 'origin-card.html').read_text()
LATIN = [('laurel', 'The laurel', 'The mark for Latin in the flag library'), ('rome', 'The flag of Rome', 'Latin began in and around the city'), ('papal', 'The papal flag', 'Papal States 1825 to 1870, and the Vatican today'), ('papal-plain', 'The papal flag, no keys', 'Papal States 1808 to 1870')]
show = ''.join(f'<figure><div class="crop">{re.sub(chr(60) + "svg class=.flag.*?</svg>", lambda m: mark(k), card, flags=re.S)}</div><figcaption>{mark(k, "bigmark")}<span><b>{n}</b>{t}</span></figcaption></figure>' for k, n, t in LATIN)
# last root that a person can still read, per word, from Wiktionary, 25 December 2026: 286 hard words and 172 words mixed on purpose
ROOTS = [('laurel', 'Latin', 206, 30, 'sanguine, lucid, placate'), ('greek', 'Ancient Greek', 37, 6, 'apathy, laconic, melancholy'), ('french', 'French', 17, 12, 'connoisseur, malaise'), ('english', 'Old English', 12, 26, 'gainsay, dusk, yearn'), ('german', 'German', 3, 10, 'zeitgeist, angst'), ('norse', 'Old Norse', 2, 11, 'gullible, bleak, awe'), ('italian', 'Italian', 2, 4, 'capricious, bravura'), ('spanish', 'Spanish', 2, 3, 'quixotic, guerrilla'), ('hindi', 'Sanskrit, Hindi', 0, 8, 'karma, guru, avatar'), ('dutch', 'Dutch', 0, 6, 'maelstrom, aloof'), (None, 'About 30 others', 5, 56, 'algorithm, kowtow, taboo')]
A, B = 286, 172
assert sum(r[2] for r in ROOTS) == A and sum(r[3] for r in ROOTS) == B, (sum(r[2] for r in ROOTS), sum(r[3] for r in ROOTS))
pc = lambda n, of: '0' if not n else '1' if round(100 * n / of) == 0 else str(round(100 * n / of))
bar = lambda n, of, what: f'<td title="{n} of {of} {what}"><div class="cell"><i style="width:{100 * n / of / .73:.1f}%"></i><em>{pc(n, of)}%</em></div></td>'
table = '<table><thead><tr><th></th><th>286 hard words</th><th>172 words, mixed on purpose</th></tr></thead><tbody>' + ''.join(f'<tr><th scope="row"><span class="root">{mark(k, "m") if k else "<i class=m></i>"}<span>{n}<small>{ex}</small></span></span></th>{bar(a, A, "hard words")}{bar(b, B, "mixed words")}</tr>' for k, n, a, b, ex in ROOTS) + '</tbody></table>'
page = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Roots: a mark for Latin</title>
<style>
{css}
/*alone*/html {{ background: #0c0c0c; }} main {{ padding: 40px 24px; }}/*end*/
main {{ display: grid; grid-template-columns: minmax(0, 1fr); gap: 64px; max-width: 1240px; margin: 0 auto; }}
.four {{ display: grid; grid-template-columns: repeat(2, 375px); gap: 48px 40px; justify-content: center; }}
figure {{ margin: 0; }} .crop {{ position: relative; flex: none; width: 375px; max-width: 100%; height: 312px; overflow: hidden; border-radius: 24px; background: var(--page); }} .crop .scr {{ top: -104px; border-radius: 0; box-shadow: none; pointer-events: none; }}
figcaption {{ display: flex; align-items: center; gap: 16px; margin-top: 20px; font-size: 15px; line-height: 20px; color: var(--ink3); }} figcaption b {{ display: block; font-size: 17px; line-height: 24px; color: var(--ink); }} .bigmark {{ width: 64px; height: 64px; border-radius: 50%; flex: none; }}
table {{ width: 100%; max-width: 860px; margin: 0 auto; border-collapse: collapse; font-size: 15px; color: var(--ink2); }} th {{ text-align: left; font-weight: 600; }} thead th {{ color: var(--ink3); font-size: 14px; padding: 0 0 12px; }} td, tbody th {{ padding: 8px 0; }} tbody th {{ width: 38%; }} td {{ width: 31%; padding-right: 16px; }}
.root {{ display: flex; align-items: center; gap: 14px; color: var(--ink); }} .m {{ display: block; width: 24px; height: 24px; border-radius: 50%; flex: none; }} small {{ display: block; font-size: 13px; line-height: 18px; font-weight: 400; color: var(--ink3); }}
.cell {{ display: flex; align-items: center; gap: 8px; padding-right: 40px; }} .cell i {{ height: 10px; border-radius: 0 4px 4px 0; background: var(--ink2); }} .cell em {{ font-style: normal; font-variant-numeric: tabular-nums; margin-right: -40px; }} tr:hover .cell i {{ background: var(--ink); }}
@media (max-width: 860px) {{ .four {{ grid-template-columns: 375px; gap: 40px; }} figure {{ display: flex; gap: 28px; align-items: center; }} figcaption {{ display: block; margin: 0; }} .bigmark {{ display: block; margin-bottom: 14px; }} .four {{ grid-template-columns: minmax(0, 1fr); }} }}
@media (max-width: 620px) {{ figure {{ display: block; }} figcaption {{ display: flex; margin-top: 16px; }} .bigmark {{ margin: 0; }} .cell {{ padding-right: 34px; gap: 5px; }} .cell em {{ margin-right: -34px; font-size: 13px; }} td {{ width: 27%; padding-right: 6px; }} tbody th {{ width: 46%; }} .root {{ gap: 9px; }} }}
</style>
</head>
<body>
<main>
<div class="four">{show}</div>
{table}
</main>
</body>
</html>
'''
(here.parent / 'p16.html').write_text(page)
if len(sys.argv) > 1: (pathlib.Path(sys.argv[1]) / 'p16_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S))
