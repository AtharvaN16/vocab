import base64, json, pathlib
here = pathlib.Path(__file__).parent
img = here.parent / 'ask-ai-sudoku' / 'img'
enc = lambda p: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted(img.glob('*.png'))}
imgs |= {'sym/' + p.stem: enc(p) for p in sorted((img / 'sym').glob('*.png'))}
page = (here / 'page.src.html').read_text()
(here.parent / 'ask-ai-sudoku-parts.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
