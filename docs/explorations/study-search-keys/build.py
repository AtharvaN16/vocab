import base64, json, pathlib
here = pathlib.Path(__file__).parent
def enc(p):
    kind = 'jpeg' if p.suffix == '.jpg' else 'png'
    return f'data:image/{kind};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').iterdir()) if p.suffix in ('.png', '.jpg')}
page = (here / 'page.src.html').read_text()
(here.parent / 'study-search-keys.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
