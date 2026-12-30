import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent; two = ex / 'describe-collection-2'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {n: b64(two / 'img' / f'{n}.webp') for n in ('surface', 'shape', 'skeleton', 'g-undo')}; imgs['words'] = b64(two / 'words.webp')
for p in (ex / 'collections-edit-open' / 'img').glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil', 'icon-c4') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0', 'c1', 'c2')): imgs[n] = b64(p)
imgs['s-ask'] = b64(ex / 'word-page-parts' / 'p14' / 'img' / 's-ask.webp'); imgs['keyboard'] = b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')
for c in ('fr', 'de', 'es', 'kr', 'us'): imgs[f'f-{c}'] = 'data:image/svg+xml;base64,' + base64.b64encode((ex.parent.parent / f'app/Vocab/Assets.xcassets/Flags/flag-{c}.imageset/flag-{c}.svg').read_bytes()).decode()
for n in ('lead', 'plus', 'cards', 'shuffle', 'study'): imgs[f'd-{n}'] = b64(ex / 'card-open' / 'img' / f'd-{n}.webp')
for n in ('near', 'far'): imgs[n] = b64(ex / 'card-open' / 'img' / f'{n}.webp')
page = (here / 'page.src.html').read_text()
for f in ('words.js', 'engine.js', 'paint.js', 'concepts.js'): page = page.replace(f'/*{f}*/', ((two if f == 'words.js' else here) / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (ex / 'collections-edit-open' / 'img' / 'size.json').read_text())
(ex / 'describe-entry-7.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
