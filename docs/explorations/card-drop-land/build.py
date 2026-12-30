import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
b64 = lambda n: 'data:image/webp;base64,' + base64.b64encode((here / 'img' / f'{n}.webp').read_bytes()).decode()
imgs = {p.stem: b64(p.stem) for p in sorted((here / 'img').glob('*.webp')) if p.stem not in ('deck', 'card')}
page = (here / 'page.src.html').read_text().replace('__DECK__', b64('deck')).replace('__CARD__', b64('card'))
for f in ('sim.js', 'phone.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs))
(here.parent / 'card-drop-land.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
