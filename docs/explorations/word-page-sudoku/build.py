import base64, json, pathlib
here = pathlib.Path(__file__).parent
imgs = json.dumps({p.stem: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.png'))} | {'sym/' + p.stem: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img' / 'sym').glob('*.png'))})
page = (here / 'page.src.html').read_text()
(here.parent / 'word-page-sudoku.html').write_text(page.replace('__IMG__', imgs))
