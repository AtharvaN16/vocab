import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {n: b64(here / 'img' / f'{n}.webp') for n in ('surface', 'shape', 'skeleton', 'g-undo')}; imgs['words'] = b64(here / 'words.webp')
for p in (ex / 'collections-edit-open' / 'img').glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil', 'icon-c4') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0', 'c1')): imgs[n] = b64(p)
imgs['s-ask'] = b64(ex / 'word-page-parts' / 'p14' / 'img' / 's-ask.webp'); imgs['keyboard'] = b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')
page = (here / 'page.src.html').read_text()
for f in ('words.js', 'engine.js', 'paint.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (ex / 'collections-edit-open' / 'img' / 'size.json').read_text())
(ex / 'describe-collection-2.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*url\*/.*?/\*end\*/', '', page, flags=re.S)
    for a, b in ((' html { background: var(--page); }', ''), ('padding: 20px 24px; min-height: 100vh; }', 'padding: 0; }'), ('(w - 48 - 16 * (n - 1)) / n / 375, .22, .8)); } }', '(w - 22 - 16 * (n - 1)) / n / 375, .22, .8)); } }')):
        assert p.count(a) == 1, a
        p = p.replace(a, b)
    pathlib.Path(sys.argv[1]).write_text(p)
