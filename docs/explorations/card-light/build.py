import base64, json, pathlib
here = pathlib.Path(__file__).parent
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text().replace('__PATHS__', (here / 'img' / 'paths.json').read_text()).replace('__IMG__', json.dumps(imgs))
(here.parent / 'card-light.html').write_text(page)
