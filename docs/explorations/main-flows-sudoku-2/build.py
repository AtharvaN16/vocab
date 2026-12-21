import base64, json, pathlib
here = pathlib.Path(__file__).parent
def enc(p):
    kind = 'jpeg' if p.suffix == '.jpg' else 'png'
    return f'data:image/{kind};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').glob('*.png'))}
imgs |= {'sym/' + p.stem: enc(p) for p in sorted((here / 'img' / 'sym').glob('*.png'))}
imgs |= {'today/' + p.stem: enc(p) for p in sorted((here / 'img' / 'today').glob('*.jpg'))}
page = (here / 'page.src.html').read_text()
(here.parent / 'main-flows-sudoku-2.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
