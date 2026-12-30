import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent; two = ex / 'describe-collection-2'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {n: b64(two / 'img' / f'{n}.webp') for n in ('surface', 'shape', 'skeleton', 'g-undo')}; imgs['words'] = b64(two / 'words.webp'); imgs |= {p.stem: b64(p) for p in (here / 'img').glob('*.webp')}
for p in (ex / 'collections-edit-open' / 'img').glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil', 'icon-c4') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0', 'c1')): imgs[n] = b64(p)
imgs['s-ask'] = b64(ex / 'word-page-parts' / 'p14' / 'img' / 's-ask.webp'); imgs['keyboard'] = b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')
page = (here / 'page.src.html').read_text()
for f in ('words.js', 'engine.js', 'paint.js'): page = page.replace(f'/*{f}*/', ((two if f == 'words.js' else here) / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (ex / 'collections-edit-open' / 'img' / 'size.json').read_text())
(ex / 'describe-collection-3.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*url\*/.*?/\*end\*/', '', page, flags=re.S)
    for a, b in ((' html { background: var(--page); }', ''), ('padding: 20px 24px; min-height: 100vh; }', 'padding: 0; }'), ('cl((w - 48 - 14) / 2 / 375', 'cl((w - 22 - 14) / 2 / 375')):
        assert p.count(a) == 1, a
        p = p.replace(a, b)
    pathlib.Path(sys.argv[1]).write_text(p)
