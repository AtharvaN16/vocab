import base64, json, pathlib
here = pathlib.Path(__file__).parent
mime = {'.png': 'image/png', '.jpg': 'image/jpeg'}
enc = lambda p: f'data:{mime[p.suffix]};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').iterdir()) if p.suffix in mime}
page = (here / 'page.src.html').read_text()
(here.parent / 'search-sudoku-parts.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
