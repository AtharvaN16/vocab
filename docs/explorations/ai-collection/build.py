"""Builds ../ai-collection.html from this folder and the app pictures of collections-edit-open."""
import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent; shots = ex / 'collections-edit-open' / 'img'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p) for p in (here / 'img').glob('*.webp')}
for p in shots.glob('*.webp'):
    if p.stem in ('status', 'g-pencil', 'icon-c4') or any(p.stem in (f'icon-{t}', f'name-{t}', f'count-{t}') or p.stem.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0')): imgs[p.stem] = b64(p)
page = (here / 'page.src.html').read_text()
for f in ('words.js', 'track.js', 'paint.js', 'phone.js', 'concepts.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (shots / 'size.json').read_text())
(ex / 'ai-collection.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
