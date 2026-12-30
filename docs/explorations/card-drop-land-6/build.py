import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; one, two, three = (here.parent / f'card-drop-land{s}' for s in ('', '-2', '-3'))
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p) for d in (one, two) for p in sorted((d / 'img').glob('*.webp')) if p.stem not in ('deck', 'card', 'mark-lit', 'toast') and not p.stem.startswith('mini-')}
page = (here / 'page.src.html').read_text().replace('__DECK__', b64(one / 'img/deck.webp')).replace('__CARD__', b64(one / 'img/card.webp'))
for f in (one / 'sim.js', two / 'sim2.js', here / 'sim6.js', one / 'phone.js', two / 'phone2.js', three / 'phone3.js', here / 'phone6.js'): assert page.count(f'/*{f.name}*/') == 1, f; page = page.replace(f'/*{f.name}*/', f.read_text())
empty = 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'
imgs |= {p.stem: empty for p in (two / 'img').glob('mini-*.webp')}
page = page.replace('__IMG__', json.dumps(imgs))
(here.parent / 'card-drop-land-6.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
