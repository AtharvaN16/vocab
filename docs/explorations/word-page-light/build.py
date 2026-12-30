"""Builds ../word-page-light.html from this folder and the deck pictures of card-light and card-open."""
import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent
b64 = lambda p: f'data:image/{p.suffix[1:]};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p) for p in sorted((here / 'img').glob('*.webp'))}
imgs['status'] = b64(ex / 'collections-edit-open' / 'img' / 'status.webp'); imgs['base'] = b64(ex / 'card-light' / 'img' / 'base.webp')
size = {n: json.loads((here / f'{n}-size.json').read_text()) for n in 'sc' if (here / f'{n}-size.json').exists()}
page = (here / 'page.src.html').read_text()
for f in ('track.js', 'paint.js', 'phone.js', 'concepts.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', json.dumps(size))
(ex / 'word-page-light.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S); assert p.count('<body>') == 1; p = p.replace('<script src="top-two-thirds.js" data-strip></script>', '')
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
