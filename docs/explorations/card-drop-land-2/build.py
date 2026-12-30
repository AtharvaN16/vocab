import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; one = here.parent / 'card-drop-land'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
skip = ('deck', 'card', 'mark-lit', 'toast')
imgs = {p.stem: b64(p) for d in (one, here) for p in sorted((d / 'img').glob('*.webp')) if p.stem not in skip}
imgs['row-new-on'] = imgs.pop('row-light-on')
page = (here / 'page.src.html').read_text().replace('__DECK__', b64(one / 'img/deck.webp')).replace('__CARD__', b64(one / 'img/card.webp'))
for f in (one / 'sim.js', here / 'sim2.js', one / 'phone.js', here / 'phone2.js'): assert f'/*{f.name}*/' in page, f; page = page.replace(f'/*{f.name}*/', f.read_text())
page = page.replace('__IMG__', json.dumps(imgs))
(here.parent / 'card-drop-land-2.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
