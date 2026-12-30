import base64, json, pathlib
here = pathlib.Path(__file__).parent; ex = here.parent
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {}
for p in (ex / 'collections-edit-open' / 'img').glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil', 'icon-c4') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0', 'c1')): imgs[n] = b64(p)
imgs['s-ask'] = b64(ex / 'word-page-parts' / 'p14' / 'img' / 's-ask.webp'); imgs['keyboard'] = b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')
page = (here / 'page.src.html').read_text()
for f in ('engine.js', 'words.js', 'paint.js', 'concepts.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (ex / 'collections-edit-open' / 'img' / 'size.json').read_text())
(ex / 'describe-collection.html').write_text(page); print(len(page))
