import base64, json, pathlib
here = pathlib.Path(__file__).parent; ex = here.parent; col = ex / 'collections-edit-open' / 'img'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {'keyboard': b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')}
for p in col.glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0')): imgs[n] = b64(p)
page = (here / 'page.src.html').read_text()
for f in ('base.js', 'tap.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (col / 'size.json').read_text())
(ex / 'describe-entry-13.html').write_text(page); print(len(page))
