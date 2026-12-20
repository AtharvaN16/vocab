import base64, json, pathlib
here = pathlib.Path(__file__).parent
enc = lambda p: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').glob('*.png'))}
for sub in ('sym', 'q'):
    imgs |= {f'{sub}/{p.stem}': enc(p) for p in sorted((here / 'img' / sub).glob('*.png'))}
page = (here / 'page.src.html').read_text()
engine = (here / 'edge.js').read_text()
(here.parent / 'word-page-centred.html').write_text(page.replace('__IMG__', json.dumps(imgs)).replace('/*EDGE*/', engine))
print('built')
