import json, base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; parts = here.parent; inline = parts / 'edit-in-place'
# the inline editing is not copied: its own files are loaded as they are, and the few places that change are named here
def swap(text, pairs):
    for a, b in pairs:
        assert text.count(a) == 1, (text.count(a), a); text = text.replace(a, b)
    return text
used = re.search(r"used = '([^']+)'", (inline / 'build.py').read_text())[1].split()
files = [p for d in ('p14', 'p21', 'p22', 'p28') for p in sorted((parts / d / 'img').glob('*.webp'))] + sorted((parts / 'hold-to-edit/img').glob('*.png')) + sorted((inline / 'img').glob('*.*g')) + sorted((parts.parent / 'card-open/img').glob('*.webp'))
data = lambda p: f'data:image/{p.suffix[1:].replace("jpg", "jpeg")};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem.removeprefix('m-'): data(p) for p in files if p.stem.removeprefix('m-') in used}; assert not set(used) - set(imgs), set(used) - set(imgs)
imgs['ex'] = data(here / 'img/m-ex.webp')
style = (inline / 'page.src.html').read_text(); style = style[style.index('\n.scr {'):style.index('</style>')]; style = '\n'.join(l for l in style.split('\n') if not l.startswith('main {'))
sim = swap((inline / 'sim.js').read_text(), [('o.from = s.home ? BASE[o.k] ?? y[s.aim] : y[s.aim];', "o.from = s.home ? o.k === 'e' ? this.mid(s, o.it.of) - h / 2 : BASE[o.k] ?? y[s.aim] : y[s.aim];")])
phone = swap((inline / 'phone.js').read_text(), [('mix(seen * page, 1, mine ? open : 0)', 'mix(seen * page, 1, mine ? open * cl(m.L[i.id]?.at(t) ?? 0) : 0)')])
hand = (inline / 'page.js').read_text(); hand = hand[hand.index('let g = null;'):hand.index('/* ---- the page ---- */')]
hand = swap(hand, [("g.side = s.open && (!o.on || s.mode === 'edit' && !s.list && [undefined, 'text', 'word', 'field'].includes(g.n));", 'g.side = s.open && !o.on;')])
js = '\n'.join([(inline / 'base.js').read_text(), (inline / 'data.js').read_text(), sim, phone, (here / 'flow.js').read_text(), (here / 'page.js').read_text().replace('/*HANDS*/', hand)])
page = (here / 'page.src.html').read_text().replace('/*INLINE*/', style).replace('__IMG__', json.dumps(imgs)).replace('__JS__', js)
(parts / 'start-to-end.html').write_text(re.sub(r'/\*FRAME\*/|/\*END\*/', '', page)); print(len(page))
if len(sys.argv) > 1:
    out = pathlib.Path(sys.argv[1]); (out / 'ste.js').write_text(js); (out / 'start-to-end_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/|/\*FRAME\*/.*?/\*END\*/', '', page, flags=re.S).replace('padding: 12px 24px; }', 'padding: 0; }').replace('const nested = ', 'const nested = true || '))
