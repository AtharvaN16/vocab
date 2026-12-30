import base64, json, pathlib
here = pathlib.Path(__file__).parent; ex = here.parent; two = ex / 'describe-collection-2'; col = ex / 'collections-edit-open' / 'img'
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {n: b64(two / 'img' / f'{n}.webp') for n in ('surface', 'shape', 'g-undo')}; imgs['words'] = b64(two / 'words.webp')
for p in col.glob('*.webp'):
    n = p.stem
    if n in ('status', 'k-close', 'g-pencil', 'icon-c4') or any(n in (f'icon-{t}', f'name-{t}', f'count-{t}') or n.startswith(f'mini-{t}-') for t in ('all', 'fav', 'c0')): imgs[n] = b64(p)
imgs['keyboard'] = b64(ex / 'look-up-definition' / 'img' / 'keyboard.webp')
for n in ('lead', 'plus', 'cards', 'shuffle', 'study'): imgs[f'd-{n}'] = b64(ex / 'card-open' / 'img' / f'd-{n}.webp')
for n in ('near', 'far'): imgs[n] = b64(ex / 'card-open' / 'img' / f'{n}.webp')
page = (here / 'page.src.html').read_text()
for f in ('words.js', 'engine.js', 'paint.js', 'flow.js', 'save.js', 'glints.js'): page = page.replace(f'/*{f}*/', ((two if f == 'words.js' else here) / f).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__SIZE__', (col / 'size.json').read_text())
(ex / 'describe-entry-11.html').write_text(page); print(len(page))
