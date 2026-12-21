import base64, json, pathlib
here = pathlib.Path(__file__).parent
src = here.parent / 'word-page-centred' / 'img'
enc = lambda p: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted(src.glob('*.png'))}
imgs |= {f'sym/{p.stem}': enc(p) for p in sorted((src / 'sym').glob('*.png'))}
page = (here / 'page.src.html').read_text()
(here.parent / 'word-page-edge-review.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
print('built')
