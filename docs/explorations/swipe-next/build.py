# builds ../swipe-next.html from the shared player in ../swipe-wow (page, code, pictures) and next.js
import base64, json, pathlib, re
here = pathlib.Path(__file__).parent; base = here.parent / 'swipe-wow'
code, own, words = (base / 'code.js').read_text(), (here / 'next.js').read_text(), json.loads((base / 'img/words.json').read_text())
used = [words.index(w) for w in re.findall(r"'(\w+)'", own[own.index('const ORDER'):own.index('const SWIPES')])]
a = code.index('const CONCEPTS = ['); b = code.index('\n];', a) + 3
code = code[:a] + own + code[b:]
def swap(s, old, new):
    assert s.count(old) == 1, old
    return s.replace(old, new)
code = swap(code, "[['', 'All six'], ...CONCEPTS.map(", "[['', 'All'], ...CONCEPTS.filter(c => !c.plain).map(")
code = code.replace("if (!pick) open(f.dataset.id)", "if (!pick && f.dataset.id !== 'now') open(f.dataset.id)")
page = (base / 'page.src.html').read_text()
page = swap(page, '<title>Six ways to swipe</title>', '<title>The same swipe, one step better</title>')
page = swap(page, '.dot { position', ".cast { position: absolute; inset: 0; border-radius: 30px; opacity: 0; box-shadow: 0 10px 22px rgba(0,0,0,.42), 0 26px 60px rgba(0,0,0,.5); }\n.all figure[data-id=now] .pw, .all figure[data-id=now] .open { cursor: default; }\n.dot { position")
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((base / 'img').glob('*.webp')) if not p.stem.startswith('text-') or int(p.stem[5:]) in used}
page = page.replace('__CODE__', code).replace('__PATHS__', (base / 'img/paths.json').read_text()).replace('__WORDS__', json.dumps(words)).replace('__IMG__', json.dumps(imgs))
(here.parent / 'swipe-next.html').write_text(page)
print(len(page))
